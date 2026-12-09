<?php
declare(strict_types=1);

$hero_badge    = $args['badge'] ?? 'WordPress Code-First Starter';
$hero_title    = $args['title'] ?? get_bloginfo('name');
$hero_subtitle = $args['subtitle'] ?? get_bloginfo('description');
?>
<section class="hero">
    <div class="container">
        <span class="badge"><?php echo esc_html($hero_badge); ?></span>
        <h1><?php echo esc_html($hero_title); ?></h1>
        <p class="lead"><?php echo esc_html($hero_subtitle); ?></p>
        <div class="hero-actions">
            <a class="btn btn-primary" href="<?php echo esc_url(admin_url()); ?>">Buka WP Admin</a>
            <a class="btn btn-secondary" href="#posts">Lihat Artikel</a>
        </div>
    </div>
</section>
