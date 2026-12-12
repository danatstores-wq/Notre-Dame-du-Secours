// Static fallback for Android's bundled file:// WebView.
// Keep this data available without fetching a local JSON file.
window.BUNDLED_IMPORTANT_LINKS = {
  version: 1,
  languages: ["ar", "fr", "it", "en"],
  links: [
    {
      id: "maronite-patriarchate",
      title: { ar: "البطريركية المارونية", fr: "Patriarcat maronite", it: "Patriarcato maronita", en: "Maronite Patriarchate" },
      urls: { ar: "https://bkerki.org/", fr: "https://bkerki.org/", it: "https://bkerki.org/", en: "https://bkerki.org/" },
      order: 1, enabled: true
    },
    {
      id: "maronite-eparchies",
      title: { ar: "الأبرشية المارونية", fr: "Éparchie maronite", it: "Eparchia maronita", en: "Maronite Eparchy" },
      urls: { ar: "https://bkerki.org/eparchy/", fr: "https://bkerki.org/eparchy/", it: "https://bkerki.org/eparchy/", en: "https://bkerki.org/eparchy/" },
      order: 2, enabled: true
    },
    {
      id: "vatican",
      title: { ar: "الكرسي الرسولي – الفاتيكان", fr: "Saint-Siège – Vatican", it: "Santa Sede – Vaticano", en: "Holy See – Vatican" },
      urls: {
        ar: "https://www.vatican.va/content/vatican/ar.html",
        fr: "https://www.vatican.va/content/vatican/fr.html",
        it: "https://www.vatican.va/content/vatican/it.html",
        en: "https://www.vatican.va/content/vatican/en.html"
      },
      order: 3, enabled: true
    },
    {
      id: "catholic-news",
      title: { ar: "أخبار كاثوليكية", fr: "Actualités catholiques", it: "Notizie cattoliche", en: "Catholic News" },
      urls: {
        ar: "https://www.vaticannews.va/ar.html",
        fr: "https://www.vaticannews.va/fr.html",
        it: "https://www.vaticannews.va/it.html",
        en: "https://www.vaticannews.va/en.html"
      },
      order: 4, enabled: true
    },
    {
      id: "parish-website",
      title: { ar: "موقع الرعية", fr: "Site de la paroisse", it: "Sito della parrocchia", en: "Parish Website" },
      urls: {
        ar: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/",
        fr: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/",
        it: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/",
        en: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/"
      },
      order: 5, enabled: true
    }
  ]
};
