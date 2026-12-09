<?php
/**
 * Plugin Name: Custom Core Functionality
 * Description: Tempat menyimpan logika bisnis, custom REST API, shortcode, dan hooks yang terpisah dari tema.
 * Version: 1.0.0
 * Author: Muhammad Farel Al Ghozali
 */

declare(strict_types=1);

if (!defined('ABSPATH')) {
    exit;
}

// Contoh custom REST API endpoint: GET /wp-json/custom/v1/health
add_action('rest_api_init', static function (): void {
    register_rest_route('custom/v1', '/health', [
        'methods'             => 'GET',
        'permission_callback' => '__return_true',
        'callback'            => static fn (): array => [
            'status'    => 'ok',
            'timestamp' => gmdate('c'),
        ],
    ]);
});
