(() => {
  'use strict';

  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const nav = document.getElementById('nav');
  const progress = document.getElementById('scroll-progress');
  const navLinks = document.getElementById('nav-links');
  const navToggle = document.getElementById('nav-toggle');
  const sections = [...document.querySelectorAll('main section[id]')];
  const links = [...document.querySelectorAll('.nav-links a[href^="#"]')];

  const setActiveLink = () => {
    let current = sections[0];
    for (const section of sections) {
      if (section.getBoundingClientRect().top <= 160) current = section;
    }
    for (const link of links) {
      link.classList.toggle('active', link.getAttribute('href') === `#${current.id}`);
    }
  };

  let ticking = false;
  const onScroll = () => {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(() => {
      const max = document.documentElement.scrollHeight - window.innerHeight;
      const ratio = max > 0 ? window.scrollY / max : 0;
      if (progress) progress.style.width = `${Math.min(1, ratio) * 100}%`;
      if (nav) nav.classList.toggle('scrolled', window.scrollY > 12);
      setActiveLink();
      ticking = false;
    });
  };

  window.addEventListener('scroll', onScroll, { passive: true });
  window.addEventListener('resize', onScroll, { passive: true });
  onScroll();

  if (navToggle && navLinks && nav) {
    navToggle.addEventListener('click', () => {
      const open = nav.classList.toggle('nav-open');
      navToggle.setAttribute('aria-expanded', String(open));
      navToggle.setAttribute('aria-label', open ? '关闭导航' : '打开导航');
    });
    navLinks.addEventListener('click', (event) => {
      if (event.target.closest('a')) {
        nav.classList.remove('nav-open');
        navToggle.setAttribute('aria-expanded', 'false');
      }
    });
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape') {
        nav.classList.remove('nav-open');
        navToggle.setAttribute('aria-expanded', 'false');
      }
    });
  }

  const reveal = document.querySelectorAll('.reveal');
  if ('IntersectionObserver' in window && !reduced) {
    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            entry.target.classList.add('in');
            observer.unobserve(entry.target);
          }
        }
      },
      { threshold: 0.12, rootMargin: '0px 0px -6% 0px' }
    );
    reveal.forEach((node) => observer.observe(node));
  } else {
    reveal.forEach((node) => node.classList.add('in'));
  }

  document.querySelectorAll('.spotlight').forEach((card) => {
    card.addEventListener('pointermove', (event) => {
      const rect = card.getBoundingClientRect();
      card.style.setProperty('--mx', `${event.clientX - rect.left}px`);
      card.style.setProperty('--my', `${event.clientY - rect.top}px`);
    });
  });

  document.querySelectorAll('[data-copy]').forEach((button) => {
    button.addEventListener('click', async () => {
      const source = document.getElementById(button.dataset.copy);
      if (!source) return;
      const text = source.innerText;
      try {
        await navigator.clipboard.writeText(text);
      } catch {
        const area = document.createElement('textarea');
        area.value = text;
        area.style.position = 'fixed';
        area.style.opacity = '0';
        document.body.appendChild(area);
        area.select();
        document.execCommand('copy');
        area.remove();
      }
      const original = button.textContent;
      button.textContent = '已复制';
      window.setTimeout(() => {
        button.textContent = original;
      }, 1600);
    });
  });

  const typing = document.getElementById('typing');
  if (typing) {
    const full = typing.textContent;
    if (reduced || !('IntersectionObserver' in window)) {
      typing.textContent = full;
    } else {
      typing.textContent = '';
      const terminalObserver = new IntersectionObserver(
        (entries) => {
          if (!entries.some((entry) => entry.isIntersecting)) return;
          terminalObserver.disconnect();
          let index = 0;
          const step = () => {
            index += 1;
            typing.textContent = full.slice(0, index);
            if (index < full.length) window.setTimeout(step, 55);
          };
          window.setTimeout(step, 420);
        },
        { threshold: 0.4 }
      );
      terminalObserver.observe(typing.closest('.window'));
    }
  }

  const canvas = document.getElementById('embers');
  if (canvas && !reduced) {
    const ctx = canvas.getContext('2d');
    const hero = document.querySelector('.hero');
    const palette = [
      [255, 110, 42],
      [255, 170, 70],
      [245, 196, 81],
      [45, 226, 230],
    ];
    let width = 0;
    let height = 0;
    let dpr = 1;
    let particles = [];
    let raf = 0;
    let active = true;
    let last = 0;

    const make = (initial = false) => {
      const color = palette[Math.floor(Math.random() * palette.length)];
      return {
        x: Math.random() * width,
        y: initial ? Math.random() * height : height + 10,
        vx: (Math.random() - 0.5) * 0.12,
        vy: 0.1 + Math.random() * 0.42,
        r: 0.5 + Math.random() * 1.9,
        alpha: 0.15 + Math.random() * 0.65,
        color,
        phase: Math.random() * Math.PI * 2,
      };
    };

    const resize = () => {
      const rect = canvas.getBoundingClientRect();
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      width = rect.width;
      height = rect.height;
      canvas.width = Math.floor(width * dpr);
      canvas.height = Math.floor(height * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const count = Math.min(120, Math.max(34, Math.round(width / 15)));
      particles = Array.from({ length: count }, () => make(true));
    };

    const frame = (time) => {
      if (!active) return;
      if (!last) last = time;
      const delta = Math.min(32, time - last) / 16.67;
      last = time;
      ctx.clearRect(0, 0, width, height);
      ctx.globalCompositeOperation = 'lighter';

      for (const particle of particles) {
        particle.phase += 0.01 * delta;
        particle.x += particle.vx * delta + Math.sin(particle.phase) * 0.08;
        particle.y -= particle.vy * delta;
        particle.alpha -= 0.0007 * delta;
        if (particle.y < -10 || particle.alpha <= 0.02) {
          Object.assign(particle, make(false));
        }
        const [r, g, b] = particle.color;
        ctx.beginPath();
        ctx.fillStyle = `rgba(${r}, ${g}, ${b}, ${particle.alpha})`;
        ctx.arc(particle.x, particle.y, particle.r, 0, Math.PI * 2);
        ctx.fill();
        ctx.beginPath();
        ctx.fillStyle = `rgba(${r}, ${g}, ${b}, ${particle.alpha * 0.16})`;
        ctx.arc(particle.x, particle.y, particle.r * 4.2, 0, Math.PI * 2);
        ctx.fill();
      }

      ctx.globalCompositeOperation = 'source-over';
      raf = requestAnimationFrame(frame);
    };

    const start = () => {
      if (active) return;
      active = true;
      last = 0;
      raf = requestAnimationFrame(frame);
    };

    const stop = () => {
      active = false;
      cancelAnimationFrame(raf);
    };

    resize();
    raf = requestAnimationFrame(frame);
    window.addEventListener('resize', resize, { passive: true });

    if ('IntersectionObserver' in window && hero) {
      const heroObserver = new IntersectionObserver(
        (entries) => {
          if (entries[0].isIntersecting) start();
          else stop();
        },
        { threshold: 0.02 }
      );
      heroObserver.observe(hero);
    }
  }
})();
