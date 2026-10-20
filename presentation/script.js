// Showcase tabs
const img = document.getElementById('showcase-img');
const caption = document.getElementById('showcase-caption');
document.querySelectorAll('.tab').forEach(tab => {
  tab.addEventListener('click', () => {
    document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
    tab.classList.add('active');
    img.src = tab.dataset.shot;
    caption.innerHTML = tab.dataset.caption;
  });
});

// Live stats from the GitHub API (stars + total release downloads)
(async () => {
  try {
    const repo = await (await fetch('https://api.github.com/repos/qawwali6969/HyperNotch')).json();
    if (typeof repo.stargazers_count === 'number') {
      document.getElementById('stat-stars').textContent = repo.stargazers_count;
    }
    const releases = await (await fetch('https://api.github.com/repos/qawwali6969/HyperNotch/releases?per_page=100')).json();
    if (Array.isArray(releases)) {
      const downloads = releases.reduce((sum, r) =>
        sum + (r.assets || []).reduce((s, a) => s + (a.download_count || 0), 0), 0);
      document.getElementById('stat-downloads').textContent = downloads.toLocaleString('en-US');
    }
  } catch (e) { /* keep placeholders if the API is unreachable */ }
})();

// Reveal on scroll
const io = new IntersectionObserver(entries => {
  entries.forEach(en => { if (en.isIntersecting) { en.target.classList.add('visible'); io.unobserve(en.target); } });
}, { threshold: 0.12 });
document.querySelectorAll('.reveal').forEach(el => io.observe(el));
