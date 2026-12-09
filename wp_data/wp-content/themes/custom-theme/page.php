<?php
declare(strict_types=1);

get_header();
?>

<section class="section">
    <div class="container prose">
        <?php while (have_posts()) : the_post(); ?>
            <h1><?php the_title(); ?></h1>
            <div class="entry-content">
                <?php the_content(); ?>
            </div>
        <?php endwhile; ?>
    </div>
</section>

<?php
get_footer();
