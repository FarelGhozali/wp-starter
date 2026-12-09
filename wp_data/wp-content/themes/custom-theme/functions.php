<?php
declare(strict_types=1);

if (!defined('ABSPATH')) {
    exit;
}

define('CUSTOM_THEME_DIR', get_template_directory());
define('CUSTOM_THEME_URI', get_template_directory_uri());

require_once CUSTOM_THEME_DIR . '/inc/setup.php';
require_once CUSTOM_THEME_DIR . '/inc/assets.php';
require_once CUSTOM_THEME_DIR . '/inc/cpt.php';
