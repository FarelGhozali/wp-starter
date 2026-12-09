<?php
declare(strict_types=1);

if (!defined('ABSPATH')) {
    exit;
}

function custom_theme_enqueue_assets(): void
{
    $css_path = CUSTOM_THEME_DIR . '/assets/css/main.css';
    $js_path  = CUSTOM_THEME_DIR . '/assets/js/main.js';

    wp_enqueue_style(
        'custom-theme-style',
        get_stylesheet_uri(),
        [],
        wp_get_theme()->get('Version')
    );

    if (file_exists($css_path)) {
        wp_enqueue_style(
            'custom-theme-main',
            CUSTOM_THEME_URI . '/assets/css/main.css',
            ['custom-theme-style'],
            (string) filemtime($css_path)
        );
    }

    if (file_exists($js_path)) {
        wp_enqueue_script(
            'custom-theme-main',
            CUSTOM_THEME_URI . '/assets/js/main.js',
            [],
            (string) filemtime($js_path),
            true
        );
    }
}
add_action('wp_enqueue_scripts', 'custom_theme_enqueue_assets');
