<?php
declare(strict_types=1);

get_header();
?>

<article class="section single-article">
    <div class="container prose">
        <?php while (have_posts()) : the_post(); ?>
            <header class="article-header">
                <h1><?php the_title(); ?></h1>
                <p class="meta"><?php echo esc_html(get_the_date()); ?> &middot; <?php the_author(); ?></p>
            </header>
            <div class="entry-content">
                <?php the_content(); ?>
            </div>
        <?php endwhile; ?>
    </div>
</article>

<?php
get_footer();
