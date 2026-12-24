(() => {
  /* --------------------------------------------------------------------------
     1. Cycling Editorial Word ("Made for [business] decisions")
     -------------------------------------------------------------------------- */
  const words = ["business", "financial", "statistical", "visual", "actionable"];
  const cyclingEl = document.getElementById("cyclingWord");
  let wordIdx = 0;

  if (cyclingEl) {
    setInterval(() => {
      cyclingEl.classList.add("fading");
      setTimeout(() => {
        wordIdx = (wordIdx + 1) % words.length;
        cyclingEl.textContent = words[wordIdx];
        cyclingEl.classList.remove("fading");
      }, 260);
    }, 2400);
  }

  /* --------------------------------------------------------------------------
     2. Mobile Navigation Drawer
     -------------------------------------------------------------------------- */
  const menuToggle = document.getElementById("menuToggle");
  const menuClose = document.getElementById("menuClose");
  const mobileDrawer = document.getElementById("mobileDrawer");

  const setDrawer = (open) => {
    if (!mobileDrawer) return;
    mobileDrawer.classList.toggle("open", open);
    mobileDrawer.setAttribute("aria-hidden", String(!open));
    if (menuToggle) menuToggle.setAttribute("aria-expanded", String(open));
  };

  if (menuToggle) menuToggle.addEventListener("click", () => setDrawer(true));
  if (menuClose) menuClose.addEventListener("click", () => setDrawer(false));
  if (mobileDrawer) {
    mobileDrawer.querySelectorAll("a").forEach((a) => {
      a.addEventListener("click", () => setDrawer(false));
    });
  }

  /* --------------------------------------------------------------------------
     3. Interactive Blue-Card Project Carousel
     -------------------------------------------------------------------------- */
  const track = document.getElementById("carouselTrack");
  const dotsWrap = document.getElementById("carouselDots");
  const prevBtn = document.getElementById("prevSlide");
  const nextBtn = document.getElementById("nextSlide");
  const slides = track ? Array.from(track.children) : [];
  let current = 0;

  const goToSlide = (idx) => {
    if (!slides.length) return;
    current = (idx + slides.length) % slides.length;
    track.style.transform = `translateX(-${current * 100}%)`;
    slides.forEach((slide, i) => slide.classList.toggle("is-active", i === current));
    if (dotsWrap) {
      Array.from(dotsWrap.children).forEach((dot, i) => {
        dot.classList.toggle("active", i === current);
        dot.setAttribute("aria-selected", String(i === current));
      });
    }
  };
  if (slides.length) slides[0].classList.add("is-active");

  if (dotsWrap && slides.length) {
    slides.forEach((_, i) => {
      const dot = document.createElement("button");
      dot.className = "carousel-dot" + (i === 0 ? " active" : "");
      dot.setAttribute("aria-label", `Go to project ${i + 1}`);
      dot.setAttribute("role", "tab");
      dot.setAttribute("aria-selected", String(i === 0));
      dot.addEventListener("click", () => goToSlide(i));
      dotsWrap.appendChild(dot);
    });
  }

  if (prevBtn) prevBtn.addEventListener("click", () => goToSlide(current - 1));
  if (nextBtn) nextBtn.addEventListener("click", () => goToSlide(current + 1));

  /* --------------------------------------------------------------------------
     4. Single-Page Case Study Modal (All 7 Projects)
     -------------------------------------------------------------------------- */
  const PROJECTS = {
    "isotonic-budget": {
      eyebrow: "Marketing Analytics · SQL · Python · Power BI",
      title: "Where and When Should an Isotonic Drink Brand Spend Its Budget?",
      meta: "Personal portfolio project (2026) · Google Trends, NASA POWER weather, BPS SUPAS 2025 population, Kalender Lari race calendar",
      metrics: [
        ["24.1%", "of the budget to West Java"],
        ["262 weeks", "of Google search data"],
        ["12 weeks", "forecast for 6 provinces"],
        ["3.4%", "lower forecast error, but could be luck"]
      ],
      summary: "An isotonic drink brand has a fixed marketing budget for the next 12 weeks. I built a SQLite database of weekly search interest, weather, Ramadan dates, running events, and population, tested nine forecasting models in Python, and turned the result into a Power BI dashboard where the user sets the budget and how much search interest counts against population.",
      findings: [
        "With interest and population weighted equally, the budget splits into West Java 24.1%, East Java 21.6%, Central Java 19.7%, Banten 12.2%, Bali 11.6%, and Jakarta 10.8%.",
        "East Java is the safest choice: it ranks second at every weight I tested. Bali is a test market, because its share runs from 2.8% to 20.4% depending on the weight.",
        "Interest is forecast to rise into mid-March 2027, but timing matters less than place: the busiest week gets about 26% more than the quietest.",
        "On a year it had never seen, the forecast's error was 3.4% smaller than a plain 52-week average. That gain is small enough to be luck.",
        "Search interest is not sales. The dashboard suggests where to start, and cannot say what the budget will earn."
      ],
      images: [
        "assets/images/isotonic-budget-plan.png",
        "assets/images/isotonic-market-insight.png",
        "assets/images/isotonic-trust.png"
      ],
      links: [
        { label: "Dashboard (PDF)", href: "assets/files/isotonic_budget_dashboard.pdf", download: true, primary: true },
        { label: "SQL Script (.sql)", href: "assets/files/isotonic_budget_analytics.sql", download: true },
        { label: "Forecast Code (.py)", href: "assets/files/isotonic_forecast.py", download: true }
      ]
    },
    "ev-charging": {
      eyebrow: "Featured Project · Power BI · DAX · Python · Excel",
      title: "EV Charging Stations in Indonesia",
      meta: "Personal portfolio project · Geocoded Dataset of Public EV Charging Stations in Indonesia (Mendeley Data)",
      metrics: [
        ["3,028", "stations in 34 provinces"],
        ["68.1%", "located in Java"],
        ["62.0%", "run by PLN / SPKLU"],
        ["0.0%", "ultra-rapid in Maluku & Papua"]
      ],
      summary: "Where are Indonesia's public EV chargers, and where are the gaps? After cleaning 3,029 records down to 3,028 valid stations in Python, I grouped them into 6 island regions and 5 power tiers (AC slow <= 7 kW to DC ultra-rapid >= 100 kW) and built a 4-page Power BI dashboard with 10 DAX measures.",
      findings: [
        "Five provinces (DKI Jakarta 731, Jawa Barat 538, Banten 295, Jawa Timur 245, Jawa Tengah 220) hold 67.0% of all stations.",
        "PLN / SPKLU operates 1,876 stations (62.0%, 9.1% ultra-rapid), while independent operators run 715 stations (23.6%) with a much higher 20.7% ultra-rapid share.",
        "Automakers & dealerships account for 405 stations (13.4%, 5.9% ultra-rapid)."
      ],
      images: [
        "assets/images/ev-overview.png",
        "assets/images/ev-geography.png",
        "assets/images/ev-providers.png",
        "assets/images/ev-power.png"
      ],
      links: [
        { label: "Open Live Power BI", href: "https://app.powerbi.com/view?r=eyJrIjoiMTUyYmRhN2QtZWZlOS00ZGE2LWE3MDQtMWY2ODU2ZDcwZWQwIiwidCI6IjFkNTE2OWFjLWM3Y2ItNDI3NS05NzY0LWJmOGM5YzM2NGE0YyIsImMiOjEwfQ%3D%3D", external: true, primary: true },
        { label: "Dashboard (PDF)", href: "assets/files/EV_charging_dashboard.pdf", download: true },
        { label: "Written Report (PDF)", href: "assets/files/EV_charging_report.pdf", download: true }
      ]
    },
    "consumer-loan-sql": {
      eyebrow: "SQL · Relational Database · Banking Analytics",
      title: "Consumer Loan & Credit Risk SQL Analytics",
      meta: "Portfolio project (2026) · SQL, PostgreSQL, SQLite · 1,500 loans & 18,000 repayments across 10 branches",
      metrics: [
        ["1,500", "credit facilities"],
        ["Rp 693.4 B", "disbursed principal"],
        ["20.66%", "NPL principal exposure"],
        ["92.69%", "NPLs from DTI > 45%"]
      ],
      summary: "Designed a 4-table star schema (dim_borrowers, dim_branches, fct_loans, fct_repayments) inspired by my Bank BTN internship, then wrote analytical SQL queries using CTEs, Window Functions, and multi-table JOINs to pinpoint credit risk drivers.",
      findings: [
        "Borrowers with Debt-to-Income (DTI) > 45% account for 92.69% of total NPLs (26.05% default rate).",
        "KCU Sidoarjo recorded the highest branch NPL (19.08%), while KCP Surabaya Mulyosari had the strongest portfolio quality (10.87% NPL).",
        "Delinquency spikes sharply between installments 3 and 7 (4.1% to 13.9%); KPR Bersubsidi maintains a low 3.17% NPL."
      ],
      images: [
        "assets/images/sql-loan-erd.png",
        "assets/images/sql-analytics-results.png",
        "assets/images/sql-migration.png"
      ],
      links: [
        { label: "Download SQL Script (.sql)", href: "assets/files/consumer_loan_analytics.sql", download: true, primary: true },
        { label: "Download SQLite DB (.db)", href: "assets/files/consumer_loan.db", download: true }
      ]
    },
    "usd-idr-volatility": {
      eyebrow: "Time-Series Forecasting · Deep Learning · Streamlit",
      title: "Forecasting USD/IDR Volatility with LSTM, GRU & CNN",
      meta: "Group final project, Machine Learning Practicum (2026) · Python, TensorFlow/Keras, Streamlit",
      metrics: [
        ["2,555", "daily observations"],
        ["3 models", "LSTM, GRU, CNN"],
        ["2.35×10⁻⁵", "best test RMSE (LSTM)"],
        ["94.3%", "95% interval coverage"]
      ],
      summary: "Modeled ten years of daily USD/IDR exchange rates (Jun 2016–Jun 2026) using LSTM, GRU, and 1D-CNN architectures, and deployed a 6-tab Streamlit dashboard forecasting volatility for the next 30 business days.",
      findings: [
        "LSTM achieved the lowest test RMSE (2.349 × 10⁻⁵, 94.32% coverage), closely followed by CNN (2.361 × 10⁻⁵) and GRU (2.364 × 10⁻⁵).",
        "The 30-day forward forecast (8 Jun–17 Jul 2026) settles near 1.0 × 10⁻⁵ (~0.32% daily move)."
      ],
      images: [
        "assets/images/usdidr-rate.png",
        "assets/images/volatility-test.png"
      ],
      links: [
        { label: "Full Report (PDF)", href: "assets/files/USD_IDR_volatility_report.pdf", download: true, primary: true },
        { label: "Model Notebook (.ipynb)", href: "assets/files/USD_IDR_volatility_models.ipynb", download: true },
        { label: "Dashboard Code (.py)", href: "assets/files/dashboard_volatilitas.py", download: true }
      ]
    },
    "ftse-arima-portfolio": {
      eyebrow: "Time-Series Forecasting · Investments",
      title: "ARIMA Forecasts for an Optimal FTSE All-World Portfolio",
      meta: "Course project, Investment & Portfolio Management (2025) · With Queena Diva Daniel",
      metrics: [
        ["6 stocks", "FTSE All-World"],
        ["405 days", "closing prices each"],
        ["d = 1", "differenced once"],
        ["20 periods", "forecast horizon"]
      ],
      summary: "Six stocks selected by a CAPM-optimal portfolio were each modeled with their best AICc-selected ARIMA specification to evaluate whether the optimal portfolio weights remain stable over a 20-period forecast.",
      findings: [
        "Selected models: FRES ARIMA(1,1,1), RR ARIMA(0,1,0), BARC ARIMA(1,1,0), NWG ARIMA(0,1,0), STAN ARIMA(0,1,0), and IMB ARIMA(4,1,2).",
        "Three of six equities behave as random walks (0,1,0), highlighting the limits of univariate price forecasting."
      ],
      images: [],
      links: [
        { label: "Full Report (PDF)", href: "assets/files/FTSE_ARIMA_portfolio_report.pdf", download: true, primary: true }
      ]
    },
    "breast-cancer-knn": {
      eyebrow: "Machine Learning · Classification",
      title: "Breast Cancer Diagnosis with K-Nearest Neighbor",
      meta: "Course project, Machine Learning · Python, scikit-learn · Breast Cancer Wisconsin (UCI)",
      metrics: [
        ["95.61%", "best accuracy (K = 1, 3)"],
        ["94.74%", "accuracy at K = 5"],
        ["114", "test cases"],
        ["0.88", "malignant recall"]
      ],
      summary: "Built a benign vs. malignant classifier on the Wisconsin dataset, sweeping K from 1 to 20 and auditing the confusion matrix to highlight clinical false negatives.",
      findings: [
        "Best test accuracy reached 95.61% at K = 1 and K = 3.",
        "At K = 5, confusion matrix shows 71 TN, 1 FP, 5 FN, and 37 TP (5 malignant cases missed)."
      ],
      images: [],
      links: [
        { label: "Report (PDF)", href: "assets/files/Breast_cancer_KNN_report.pdf", download: true, primary: true }
      ]
    },
    "sonar-svm-knn": {
      eyebrow: "Machine Learning · Hyperparameter Tuning",
      title: "Sonar Mines vs. Rocks: SVM & KNN Tuned Two Ways",
      meta: "Course project, Machine Learning · With M. Daffa Naufal M. · UCI Connectionist Bench",
      metrics: [
        ["208", "sonar signals"],
        ["60", "frequency features"],
        ["92.86%", "best accuracy (KNN 80:20)"],
        ["92.06%", "best at 70:30 (SVM)"]
      ],
      summary: "Compared SVM and KNN across two hyperparameter optimizers (Bayesian optimization and genetic algorithm) and two train-test splits (70:30 and 80:20) on 97 rock and 111 mine signals.",
      findings: [
        "Highest test accuracy was 92.86% using KNN (80:20 split, K = 1, p = 2).",
        "At a 70:30 split, Bayesian-tuned SVM led at 92.06%, while genetic-tuned KNN was lowest at 84.13%."
      ],
      images: [],
      links: [
        { label: "Presentation Slides (PDF)", href: "assets/files/Sonar_SVM_KNN_slides.pdf", download: true, primary: true }
      ]
    }
  };

  const modal = document.getElementById("caseModal");
  const modalBody = document.getElementById("modalBody");
  const modalClose = document.getElementById("modalClose");

  const openProject = (key) => {
    const p = PROJECTS[key];
    if (!p || !modal || !modalBody) return;

    const metricsHtml = p.metrics.map(([v, l]) => `<div class="modal-metric-box"><b>${v}</b><span>${l}</span></div>`).join("");
    const findingsHtml = p.findings.map((f) => `<li>${f}</li>`).join("");
    const galleryHtml = p.images.length
      ? `<div class="modal-gallery">${p.images.map((src) => `<img src="${src}" alt="${p.title} visual">`).join("")}</div>`
      : "";
    const linksHtml = p.links.map((l) => {
      const cls = l.primary ? "btn btn-primary" : "btn btn-secondary";
      const attrs = l.external ? 'target="_blank" rel="noopener"' : (l.download ? "download" : "");
      return `<a class="${cls}" href="${l.href}" ${attrs}>${l.label}</a>`;
    }).join("");

    modalBody.innerHTML = `
      <div class="modal-eyebrow">${p.eyebrow}</div>
      <h3 class="modal-title" id="modalTitle">${p.title}</h3>
      <p class="modal-meta">${p.meta}</p>
      <div class="modal-metrics">${metricsHtml}</div>
      <p>${p.summary}</p>
      <h4 class="modal-section-h4">Key findings</h4>
      <ul style="padding-left:1.25rem;margin:0 0 1rem;display:grid;gap:0.45rem;">${findingsHtml}</ul>
      ${galleryHtml}
      <div class="modal-downloads">${linksHtml}</div>
    `;

    modal.classList.add("open");
    document.body.style.overflow = "hidden";
  };

  const closeModal = () => {
    if (!modal) return;
    modal.classList.remove("open");
    document.body.style.overflow = "";
  };

  document.querySelectorAll("[data-open-project]").forEach((btn) => {
    btn.addEventListener("click", () => openProject(btn.getAttribute("data-open-project")));
  });

  if (modalClose) modalClose.addEventListener("click", closeModal);
  if (modal) {
    modal.addEventListener("click", (e) => {
      if (e.target === modal) closeModal();
    });
  }
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") closeModal();
  });

  /* --------------------------------------------------------------------------
     5. Impeccable Scroll Choreography, Reading Progress & Tabular Count-Up
     -------------------------------------------------------------------------- */
  const prefersReduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  const root = document.documentElement;
  const devicesStage = document.querySelector(".devices-stage");

  if (!prefersReduced) {
    root.classList.add("js-motion");
  }

  let ticking = false;
  const updateScroll = () => {
    ticking = false;
    const maxScroll = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
    const progress = Math.min(1, Math.max(0, window.scrollY / maxScroll));
    root.style.setProperty("--scroll-progress", progress.toFixed(4));

    if (devicesStage && !prefersReduced) {
      const rect = devicesStage.getBoundingClientRect();
      const vh = window.innerHeight || 800;
      const p = Math.min(1, Math.max(0, (vh - rect.top) / (vh * 0.72)));
      devicesStage.style.setProperty("--stage-p", p.toFixed(4));
    }
  };

  window.addEventListener("scroll", () => {
    if (!ticking) {
      ticking = true;
      requestAnimationFrame(updateScroll);
    }
  }, { passive: true });
  updateScroll();

  /* Section reveal & experience stagger */
  const revealTargets = document.querySelectorAll(".reveal");
  if ("IntersectionObserver" in window && !prefersReduced) {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add("in-view");
          io.unobserve(entry.target);
        }
      });
    }, { threshold: 0.16 });
    revealTargets.forEach((el) => io.observe(el));
  } else {
    revealTargets.forEach((el) => el.classList.add("in-view"));
  }

  /* Active nav oval indicator by section */
  const navLinks = Array.from(document.querySelectorAll(".nav-links .nav-item"));
  const sections = navLinks
    .map((a) => document.querySelector(a.getAttribute("href")))
    .filter(Boolean);

  if ("IntersectionObserver" in window && sections.length) {
    const navIo = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          const id = "#" + entry.target.id;
          navLinks.forEach((a) => a.classList.toggle("is-current", a.getAttribute("href") === id));
        }
      });
    }, { rootMargin: "-35% 0px -55% 0px" });
    sections.forEach((sec) => navIo.observe(sec));
  }

  /* Tabular count-up for counter section */
  const countEls = document.querySelectorAll("[data-count]");
  if ("IntersectionObserver" in window && countEls.length && !prefersReduced) {
    const countIo = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return;
        const el = entry.target;
        const target = Number(el.getAttribute("data-count")) || 0;
        const start = performance.now();
        const duration = 680;
        const tick = (now) => {
          const t = Math.min(1, (now - start) / duration);
          const eased = 1 - Math.pow(1 - t, 3);
          el.textContent = Math.round(target * eased).toLocaleString("en-US");
          if (t < 1) requestAnimationFrame(tick);
        };
        requestAnimationFrame(tick);
        countIo.unobserve(el);
      });
    }, { threshold: 0.5 });
    countEls.forEach((el) => countIo.observe(el));
  }
})();
