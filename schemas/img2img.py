IMG2IMG_SCHEMA = {
    'init_images': {
        'type': list,
        'required': True
    },
    'resize_mode': {
        'type': int,
        'required': False,
        'default': 0
    },
    'denoising_strength': {
        'type': float,
        'required': False,
        'default': 0.75
    },
    'image_cfg_scale': {
        'type': float,
        'required': False,
        'default': None
    },
    'mask': {
        'type': str,
        'required': False,
        'default': None
    },
    'mask_blur': {
        'type': int,
        'required': False,
        'default': None
    },
    'mask_blur_x': {
        'type': int,
        'required': False,
        'default': 4
    },
    'mask_blur_y': {
        'type': int,
        'required': False,
        'default': 4
    },
    'inpainting_fill': {
        'type': int,
        'required': False,
        'default': 0
    },
    'inpaint_full_res': {
        'type': bool,
        'required': False,
        'default': True
    },
    'inpaint_full_res_padding': {
        'type': int,
        'required': False,
        'default': 0
    },
    'inpainting_mask_invert': {
        'type': int,
        'required': False,
        'default': 0
    },
    'initial_noise_multiplier': {
        'type': float,
        'required': False,
        'default': None
    },
    'prompt': {
        'type': str,
        'required': False,
        'default': ''
    },
    'styles': {
        'type': list,
        'required': False,
        'default': []
    },
    'seed': {
        'type': int,
        'required': False,
        'default': -1
    },
    'subseed': {
        'type': int,
        'required': False,
        'default': -1
    },
    'subseed_strength': {
        'type': float,
        'required': False,
        'default': 0
    },
    'seed_resize_from_h': {
        'type': int,
        'required': False,
        'default': -1
    },
    'seed_resize_from_w': {
        'type': int,
        'required': False,
        'default': -1
    },
    'sampler_name': {
        'type': str,
        'required': False,
        'default': 'DPM++ 2M'
    },
    'scheduler': {
        'type': str,
        'required': False,
        'default': 'Automatic'
    },
    'batch_size': {
        'type': int,
        'required': False,
        'default': 1
    },
    'n_iter': {
        'type': int,
        'required': False,
        'default': 1
    },
    'steps': {
        'type': int,
        'required': False,
        'default': 25
    },
    'cfg_scale': {
        'type': float,
        'required': False,
        'default': 5.0
    },
    'distilled_cfg_scale': {
        'type': float,
        'required': False,
        'default': 3.5
    },
    'width': {
        'type': int,
        'required': False,
        'default': 1024
    },
    'height': {
        'type': int,
        'required': False,
        'default': 1024
    },
    'restore_faces': {
        'type': bool,
        'required': False,
        'default': False
    },
    'tiling': {
        'type': bool,
        'required': False,
        'default': False
    },
    'do_not_save_samples': {
        'type': bool,
        'required': False,
        'default': False
    },
    'do_not_save_grid': {
        'type': bool,
        'required': False,
        'default': False
    },
    'negative_prompt': {
        'type': str,
        'required': False,
        'default': ''
    },
    'eta': {
        'type': float,
        'required': False,
        'default': None
    },
    's_min_uncond': {
        'type': float,
        'required': False,
        'default': None
    },
    's_churn': {
        'type': float,
        'required': False,
        'default': None
    },
    's_tmax': {
        'type': float,
        'required': False,
        'default': None
    },
    's_tmin': {
        'type': float,
        'required': False,
        'default': None
    },
    's_noise': {
        'type': float,
        'required': False,
        'default': None
    },
    'override_settings': {
        'type': dict,
        'required': False,
        'default': {}
    },
    'override_settings_restore_afterwards': {
        'type': bool,
        'required': False,
        'default': True
    },
    'script_args': {
        'type': list,
        'required': False,
        'default': []
    },
    'sampler_index': {
        'type': str,
        'required': False,
        'default': 'Euler'
    },
    'include_init_images': {
        'type': bool,
        'required': False,
        'default': False
    },
    'script_name': {
        'type': str,
        'required': False,
        'default': None
    },
    'send_images': {
        'type': bool,
        'required': False,
        'default': True
    },
    'save_images': {
        'type': bool,
        'required': False,
        'default': False
    },
    'alwayson_scripts': {
        'type': dict,
        'required': False,
        'default': {}
    }
}
