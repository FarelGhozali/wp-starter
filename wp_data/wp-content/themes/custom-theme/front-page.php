<?php
declare(strict_types=1);

get_header();

get_template_part('template-parts/hero', null, [
    'badge'    => 'Ready for Vibe Coding',
    'title'    => 'Zero-Bloat Custom WordPress Stack',
    'subtitle' => 'Edit tema di wp-content/themes/custom-theme secara langsung dengan Serena MCP, tanpa page builder berat.',
]);
?>

<section id="posts" class="section">
    <div class="container">
        <h2>Postingan Terbaru</h2>
        <?php if (have_posts()) : ?>
            <div class="post-grid">
                <?php while (have_posts()) : the_post(); ?>
                    <article id="post-<?php the_ID(); ?>" <?php post_class('card'); ?>>
                        <h3>
                            <a href="<?php the_permalink(); ?>"><?php the_title(); ?></a>
                        </h3>
                        <p class="meta"><?php echo esc_html(get_the_date()); ?></p>
                        <div class="excerpt"><?php the_excerpt(); ?></div>
                    </article>
                <?php endwhile; ?>
            </div>
        <?php else : ?>
            <p>Belum ada postingan. Buat melalui WP Admin atau WP-CLI.</p>
        <?php endif; ?>
    </div>
</section>

<?php
get_footer();
