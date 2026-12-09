<?php
declare(strict_types=1);

if (!defined('ABSPATH')) {
    exit;
}

/**
 * Daftarkan Custom Post Types & Custom Taxonomies di file ini.
 * Contoh:
 * register_post_type('project', [
 *     'label'        => 'Projects',
 *     'public'       => true,
 *     'show_in_rest' => true,
 *     'has_archive'  => true,
 *     'supports'     => ['title', 'editor', 'thumbnail', 'excerpt'],
 * ]);
 */
function custom_theme_register_post_types(): void
{
    // Tambahkan registrasi CPT proyek di sini
}
add_action('init', 'custom_theme_register_post_types');
