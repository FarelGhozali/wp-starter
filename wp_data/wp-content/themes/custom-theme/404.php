<?php
declare(strict_types=1);

get_header();
?>

<section class="section">
    <div class="container">
        <h1>404 &mdash; Halaman Tidak Ditemukan</h1>
        <p>URL yang Anda tuju tidak tersedia atau telah dipindahkan.</p>
        <a class="btn btn-primary" href="<?php echo esc_url(home_url('/')); ?>">Kembali ke Beranda</a>
    </div>
</section>

<?php
get_footer();
