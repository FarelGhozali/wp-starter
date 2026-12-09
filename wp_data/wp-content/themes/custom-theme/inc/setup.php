<?php
declare(strict_types=1);

if (!defined('ABSPATH')) {
    exit;
}

function custom_theme_setup(): void
{
    add_theme_support('title-tag');
    add_theme_support('post-thumbnails');
    add_theme_support('custom-logo', [
        'height'      => 64,
        'width'       => 200,
        'flex-height' => true,
        'flex-width'  => true,
    ]);
    add_theme_support('html5', [
        'search-form',
        'comment-form',
        'comment-list',
        'gallery',
        'caption',
        'style',
        'script',
    ]);
    add_theme_support('responsive-embeds');

    register_nav_menus([
        'primary' => __('Primary Navigation', 'custom-theme'),
        'footer'  => __('Footer Navigation', 'custom-theme'),
    ]);
}
add_action('after_setup_theme', 'custom_theme_setup');
