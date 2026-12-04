import os
import re
import io
import base64
import time
import requests
import traceback
import torch
from PIL import Image
from transformers import AutoProcessor, AutoModelForCausalLM
import runpod
from runpod.serverless.utils.rp_validator import validate
from runpod.serverless.modules.rp_logger import RunPodLogger
from requests.adapters import HTTPAdapter, Retry
from huggingface_hub import HfApi
from schemas.input import INPUT_SCHEMA
from schemas.api import API_SCHEMA
from schemas.img2img import IMG2IMG_SCHEMA
from schemas.txt2img import TXT2IMG_SCHEMA
from schemas.interrogate import INTERROGATE_SCHEMA
from schemas.sync import SYNC_SCHEMA
from schemas.download import DOWNLOAD_SCHEMA

HOST = '127.0.0.1'
PORT = '3000'
BASE_URI = 'http' + '://' + HOST + ':' + PORT
TIMEOUT = 600
POST_RETRIES = 3
FLORENCE_DIR = '/workspace/florence2'

session = requests.Session()
retries = Retry(total=10, backoff_factor=0.1, status_forcelist=[502, 503, 504])
session.mount('http' + '://', HTTPAdapter(max_retries=retries))
logger = RunPodLogger()

florence_model = None
florence_processor = None
cn_model_cache = []


# ---------------------------------------------------------------------------- #
#                        ControlNet Model Name Resolver                        #
# ---------------------------------------------------------------------------- #

def refresh_controlnet_models(job_id=None):
    global cn_model_cache
    try:
        resp = session.get(f'{BASE_URI}/controlnet/model_list?update=true', timeout=15)
        if resp.status_code == 200:
            cn_model_cache = resp.json().get('model_list', [])
            logger.info(f'ControlNet model_list: {cn_model_cache}', job_id)
    except Exception as err:
        logger.warn(f'Failed to fetch controlnet model_list: {err}', job_id)


def resolve_controlnet_models(payload, job_id):
    scripts = payload.get('alwayson_scripts')
    if not isinstance(scripts, dict):
        return

    cn_block = scripts.get('ControlNet') or scripts.get('controlnet')
    if not isinstance(cn_block, dict) or not isinstance(cn_block.get('args'), list):
        return

    if not cn_model_cache:
        refresh_controlnet_models(job_id)

    for arg in cn_block['args']:
        if not isinstance(arg, dict):
            continue
        req_model = arg.get('model', '')
        if not req_model or req_model == 'None':
            continue
        clean_req = req_model.replace('.safetensors', '').strip()
        for full_name in cn_model_cache:
            if full_name == req_model or clean_req in full_name:
                logger.info(f'Resolved ControlNet model "{req_model}" -> "{full_name}"', job_id)
                arg['model'] = full_name
                break


# ---------------------------------------------------------------------------- #
#                           Florence-2 Auto-Captioning                         #
# ---------------------------------------------------------------------------- #

def init_florence():
    global florence_model, florence_processor
    if not os.path.exists(FLORENCE_DIR) or not os.listdir(FLORENCE_DIR):
        logger.warn(f'Florence-2 directory not found or empty at {FLORENCE_DIR}, skipping auto-captioning')
        return
    try:
        logger.info('Loading Florence-2-base for scene auto-captioning...')
        device = 'cuda' if torch.cuda.is_available() else 'cpu'
        dtype = torch.float16 if torch.cuda.is_available() else torch.float32
        florence_processor = AutoProcessor.from_pretrained(FLORENCE_DIR, trust_remote_code=True)
        florence_model = AutoModelForCausalLM.from_pretrained(
            FLORENCE_DIR,
            torch_dtype=dtype,
            trust_remote_code=True
        ).to(device).eval()
        logger.info('Florence-2-base loaded successfully.')
    except Exception as err:
        logger.error(f'Failed to load Florence-2-base: {err}')


def generate_scene_caption(b64_image):
    if florence_model is None or florence_processor is None:
        return ''
    try:
        if ',' in b64_image:
            b64_image = b64_image.split(',', 1)[1]
        image_bytes = base64.b64decode(b64_image)
        image = Image.open(io.BytesIO(image_bytes)).convert('RGB')

        task_prompt = '<CAPTION>'
        device = florence_model.device
        dtype = florence_model.dtype

        inputs = florence_processor(text=task_prompt, images=image, return_tensors='pt').to(device, dtype)
        with torch.no_grad():
            generated_ids = florence_model.generate(
                input_ids=inputs['input_ids'],
                pixel_values=inputs['pixel_values'],
                max_new_tokens=60,
                num_beams=3,
                do_sample=False
            )
        generated_text = florence_processor.batch_decode(generated_ids, skip_special_tokens=False)[0]
        parsed = florence_processor.post_process_generation(
            generated_text,
            task=task_prompt,
            image_size=(image.width, image.height)
        )
        caption = parsed.get(task_prompt, '').strip()

        bad_patterns = [
            r'\b3d\s*render(ing)?\b', r'\bvideo\s*game\b', r'\bcomputer\s*generated\b',
            r'\bcgi\b', r'\bvirtual\b', r'\bavatar\b', r'\bscreenshot\b', r'\bthe image shows\b',
            r'\bmannequin\b', r'\bdoll\b', r'\btoy\b', r'\blow[\s-]*poly\b',
            r'\bblocky\b', r'\bplastic\b', r'\bflat\b', r'\bpolygon(s|al)?\b'
        ]
        for pattern in bad_patterns:
            caption = re.sub(pattern, '', caption, flags=re.IGNORECASE)
        caption = re.sub(r'\s+', ' ', caption).strip(' ,.')
        return caption
    except Exception as err:
        logger.error(f'Florence-2 captioning error: {err}')
        return ''


# ---------------------------------------------------------------------------- #
#                               Utility Functions                              #
# ---------------------------------------------------------------------------- #

def wait_for_service(url):
    retries = 0

    while True:
        try:
            requests.get(url)
            return
        except requests.exceptions.RequestException:
            retries += 1

            if retries % 15 == 0:
                logger.info('Service not ready yet. Retrying...')
        except Exception as err:
            logger.error(f'Error: {err}')

        time.sleep(0.2)


def send_get_request(endpoint):
    return session.get(
        url=f'{BASE_URI}/{endpoint}',
        timeout=TIMEOUT
    )


def send_post_request(endpoint, payload, job_id, retry=0):
    response = session.post(
        url=f'{BASE_URI}/{endpoint}',
        json=payload,
        timeout=TIMEOUT
    )

    if response.status_code == 404:
        if retry < POST_RETRIES:
            retry += 1
            logger.warn(f'Received HTTP 404 from endpoint: {endpoint}, Retrying: {retry}', job_id)
            time.sleep(0.2)
            return send_post_request(endpoint, payload, job_id, retry)

    return response


def validate_input(job):
    return validate(job['input'], INPUT_SCHEMA)


def validate_api(job):
    api = job['input']['api']
    api['endpoint'] = api['endpoint'].lstrip('/')

    return validate(api, API_SCHEMA)


def validate_payload(job):
    method = job['input']['api']['method']
    endpoint = job['input']['api']['endpoint']
    payload = job['input']['payload']
    validated_input = payload

    if endpoint == 'v1/sync':
        logger.info(f'Validating /{endpoint} payload', job['id'])
        validated_input = validate(payload, SYNC_SCHEMA)
    elif endpoint == 'v1/download':
        logger.info(f'Validating /{endpoint} payload', job['id'])
        validated_input = validate(payload, DOWNLOAD_SCHEMA)
    elif endpoint == 'sdapi/v1/txt2img':
        logger.info(f'Validating /{endpoint} payload', job['id'])
        validated_input = validate(payload, TXT2IMG_SCHEMA)
    elif endpoint == 'sdapi/v1/img2img':
        logger.info(f'Validating /{endpoint} payload', job['id'])
        validated_input = validate(payload, IMG2IMG_SCHEMA)
    elif endpoint == 'sdapi/v1/interrogate' and method == 'POST':
        logger.info(f'Validating /{endpoint} payload', job['id'])
        validated_input = validate(payload, INTERROGATE_SCHEMA)

    return endpoint, job['input']['api']['method'], validated_input


def download(job):
    source_url = job['input']['payload']['source_url']
    download_path = job['input']['payload']['download_path']
    process_id = os.getpid()
    temp_path = f"{download_path}.{process_id}"

    with requests.get(source_url, stream=True) as r:
        r.raise_for_status()
        with open(temp_path, 'wb') as f:
            for chunk in r.iter_content(chunk_size=8192):
                f.write(chunk)

    os.rename(temp_path, download_path)
    logger.info(f'{source_url} successfully downloaded to {download_path}', job['id'])

    return {
        'msg': 'Download successful',
        'source_url': source_url,
        'download_path': download_path
    }


def sync(job):
    repo_id = job['input']['payload']['repo_id']
    sync_path = job['input']['payload']['sync_path']
    hf_token = job['input']['payload']['hf_token']

    api = HfApi()

    models = api.list_repo_files(
        repo_id=repo_id,
        token=hf_token
    )

    synced_count = 0
    synced_files = []

    for model in models:
        folder = os.path.dirname(model)
        dest_path = f'{sync_path}/{model}'

        if folder and not os.path.exists(dest_path):
            logger.info(f'Syncing {model} to {dest_path}', job['id'])

            uri = api.hf_hub_download(
                token=hf_token,
                repo_id=repo_id,
                filename=model,
                local_dir=sync_path,
                local_dir_use_symlinks=False
            )

            if uri:
                synced_count += 1
                synced_files.append(dest_path)

    return {
        'synced_count': synced_count,
        'synced_files': synced_files
    }


# ---------------------------------------------------------------------------- #
#                                RunPod Handler                                #
# ---------------------------------------------------------------------------- #
def handler(job):
    validated_input = validate_input(job)

    if 'errors' in validated_input:
        return {
            'error': '\n'.join(validated_input['errors'])
        }

    validated_api = validate_api(job)

    if 'errors' in validated_api:
        return {
            'error': '\n'.join(validated_api['errors'])
        }

    endpoint, method, validated_payload = validate_payload(job)

    if 'errors' in validated_payload:
        return {
            'error': '\n'.join(validated_payload['errors'])
        }

    if 'validated_input' in validated_payload:
        payload = validated_payload['validated_input']
    else:
        payload = validated_payload

    if isinstance(payload, dict) and endpoint in ('sdapi/v1/img2img', 'sdapi/v1/txt2img'):
        resolve_controlnet_models(payload, job['id'])

    if endpoint == 'sdapi/v1/img2img' and isinstance(payload, dict):
        init_images = payload.get('init_images') or []
        base_prompt = payload.get('prompt', '')
        if init_images and '[NO_AUTO]' not in base_prompt:
            caption = generate_scene_caption(init_images[0])
            if caption:
                logger.info(f'Florence-2 scene caption: {caption}', job['id'])
                payload['prompt'] = f"{base_prompt}, {caption}" if base_prompt else caption
        elif '[NO_AUTO]' in base_prompt:
            payload['prompt'] = base_prompt.replace('[NO_AUTO]', '').strip()

    try:
        logger.info(f'Sending {method} request to: /{endpoint}', job['id'])

        if endpoint == 'v1/download':
            return download(job)
        elif endpoint == 'v1/sync':
            return sync(job)
        elif method == 'GET':
            response = send_get_request(endpoint)
        elif method == 'POST':
            response = send_post_request(endpoint, payload, job['id'])

        if response.status_code == 200:
            return response.json()
        else:
            logger.error(f'HTTP Status code: {response.status_code}', job['id'])
            logger.error(f'Response: {response.json()}', job['id'])

            return {
                'error': f'HTTP status code: {response.status_code}',
                'output': response.json(),
                'refresh_worker': True
            }
    except Exception as e:
        logger.error(f'An exception was raised: {e}')

        return {
            'error': traceback.format_exc(),
            'refresh_worker': True
        }


if __name__ == "__main__":
    wait_for_service(f'{BASE_URI}/sdapi/v1/sd-models')
    logger.info('Stable Diffusion WebUI Forge API is ready')
    refresh_controlnet_models()
    init_florence()
    logger.info('Starting RunPod Serverless...')
    runpod.serverless.start(
        {
            'handler': handler
        }
    )
