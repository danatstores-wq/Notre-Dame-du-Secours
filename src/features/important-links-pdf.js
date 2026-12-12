window.addEventListener("load", () => {
(() => {
  "use strict";
  const LANG = () => document.documentElement.lang || "en";
  const TEXT = {
    ar: {
      title:"روابط مهمّة", back:"رجوع", empty:"لا توجد روابط متاحة حالياً.",
      add:"إضافة رابط", save:"حفظ الروابط", remove:"حذف", titleField:"اسم الرابط",
      urlField:"الرابط", docs:"ملفات PDF", addPdf:"إرفاق ملف PDF", openPdf:"فتح ملف PDF",
      noPdf:"لا توجد ملفات PDF مرفقة.", uploading:"جارٍ رفع ملف PDF…", uploaded:"تم رفع ملف PDF. اضغط حفظ التغييرات لنشره.",
      announcementTab:"إعلانات الكاهن", linksSaved:"تم حفظ الروابط."
    },
    fr: {
      title:"Liens importants", back:"Retour", empty:"Aucun lien n’est disponible pour le moment.",
      add:"Ajouter un lien", save:"Enregistrer les liens", remove:"Supprimer", titleField:"Nom du lien",
      urlField:"Adresse du site", docs:"Fichiers PDF", addPdf:"Joindre un fichier PDF", openPdf:"Ouvrir le PDF",
      noPdf:"Aucun fichier PDF joint.", uploading:"Téléversement du PDF…", uploaded:"PDF téléversé. Enregistrez les modifications pour le publier.",
      announcementTab:"Annonces du curé", linksSaved:"Liens enregistrés."
    },
    it: {
      title:"Link importanti", back:"Indietro", empty:"Nessun link disponibile al momento.",
      add:"Aggiungi link", save:"Salva i link", remove:"Elimina", titleField:"Nome del link",
      urlField:"Indirizzo del sito", docs:"File PDF", addPdf:"Allega un file PDF", openPdf:"Apri PDF",
      noPdf:"Nessun file PDF allegato.", uploading:"Caricamento del PDF…", uploaded:"PDF caricato. Salva le modifiche per pubblicarlo.",
      announcementTab:"Avvisi del sacerdote", linksSaved:"Link salvati."
    },
    en: {
      title:"Important Links", back:"Back", empty:"No links are available at the moment.",
      add:"Add link", save:"Save links", remove:"Delete", titleField:"Link title",
      urlField:"Website URL", docs:"PDF documents", addPdf:"Attach PDF file", openPdf:"Open PDF",
      noPdf:"No PDF files attached.", uploading:"Uploading PDF…", uploaded:"PDF uploaded. Save changes to publish it.",
      announcementTab:"Priest Announcements", linksSaved:"Links saved."
    }
  };
  const t = () => TEXT[LANG()] || TEXT.en;
  const backLabel = () => ({ar:"رجوع",fr:"Retour",it:"Indietro",en:"Back"}[LANG()] || "Back");
  const esc = value => String(value ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
  const localized = (value, fallback="") => typeof value === "string" ? value : value?.[LANG()] || value?.en || fallback;
  const safeHttps = value => { try { const u = new URL(String(value||"")); return u.protocol === "https:" && !u.username && !u.password ? u.href : ""; } catch { return ""; } };
  // Built-in defaults: this feature must work in Android's bundled file:// WebView
  // even when fetching a local JSON asset is blocked.
  const DEFAULT_IMPORTANT_LINKS = {
    version: 1,
    languages: ["ar", "fr", "it", "en"],
    links: [
      { id: "maronite-patriarchate", title: { ar: "البطريركية المارونية", fr: "Patriarcat maronite", it: "Patriarcato maronita", en: "Maronite Patriarchate" }, urls: { ar: "https://bkerki.org/", fr: "https://bkerki.org/", it: "https://bkerki.org/", en: "https://bkerki.org/" }, order: 1, enabled: true },
      { id: "maronite-eparchies", title: { ar: "الأبرشية المارونية", fr: "Éparchie maronite", it: "Eparchia maronita", en: "Maronite Eparchy" }, urls: { ar: "https://bkerki.org/eparchy/", fr: "https://bkerki.org/eparchy/", it: "https://bkerki.org/eparchy/", en: "https://bkerki.org/eparchy/" }, order: 2, enabled: true },
      { id: "vatican", title: { ar: "الكرسي الرسولي – الفاتيكان", fr: "Saint-Siège – Vatican", it: "Santa Sede – Vaticano", en: "Holy See – Vatican" }, urls: { ar: "https://www.vatican.va/content/vatican/ar.html", fr: "https://www.vatican.va/content/vatican/fr.html", it: "https://www.vatican.va/content/vatican/it.html", en: "https://www.vatican.va/content/vatican/en.html" }, order: 3, enabled: true },
      { id: "catholic-news", title: { ar: "أخبار كاثوليكية", fr: "Actualités catholiques", it: "Notizie cattoliche", en: "Catholic News" }, urls: { ar: "https://www.vaticannews.va/ar.html", fr: "https://www.vaticannews.va/fr.html", it: "https://www.vaticannews.va/it.html", en: "https://www.vaticannews.va/en.html" }, order: 4, enabled: true },
      { id: "parish-website", title: { ar: "موقع الرعية", fr: "Site de la paroisse", it: "Sito della parrocchia", en: "Parish Website" }, urls: { ar: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/", fr: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/", it: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/", en: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/" }, order: 5, enabled: true }
    ]
  };
  window.BUNDLED_IMPORTANT_LINKS = DEFAULT_IMPORTANT_LINKS;

  let linksPayload = null;
  async function loadLinks() {
    try {
      const cloud = await window.parishCms?.load("importantLinks");
      if (cloud && Array.isArray(cloud.links)) {
        linksPayload = cloud;
      } else {
        // Always use in-code defaults before attempting a local JSON fetch.
        // Android's file:// WebView can reject fetch() for bundled local files.
        linksPayload = DEFAULT_IMPORTANT_LINKS;
      }
      if (!Array.isArray(linksPayload.links)) linksPayload.links = [];
      return linksPayload;
    } catch (error) {
      console.warn("Important Links cloud content unavailable; using bundled defaults.", error);
      linksPayload = DEFAULT_IMPORTANT_LINKS;
      return linksPayload;
    }
  }

  function ensureScreen() {
    let screen = document.getElementById("important-links-screen");
    if (screen) return screen;
    screen = document.createElement("section");
    screen.className = "feature-screen";
    screen.id = "important-links-screen";
    screen.setAttribute("aria-live","polite");
    screen.innerHTML = '<div class="screen-heading"><button class="back-btn" id="important-links-back" type="button"></button><h2 id="important-links-title"></h2></div><div class="feature-content" id="important-links-content"></div>';
    screen.querySelector("#important-links-back").textContent = backLabel();
    document.querySelector(".app-shell")?.appendChild(screen);
    screen.querySelector("#important-links-back").addEventListener("click", () => {
      screen.classList.remove("visible");
      document.getElementById("home-view")?.classList.remove("hidden");
      const nav = document.getElementById("bottom-nav"); if (nav) nav.style.display = "grid";
    });
    return screen;
  }

  async function openImportantLinks() {
    document.querySelectorAll(".feature-screen").forEach(node => node.classList.remove("visible"));
    document.getElementById("home-view")?.classList.add("hidden");
    const nav = document.getElementById("bottom-nav"); if (nav) nav.style.display = "none";
    const screen = ensureScreen();
    screen.classList.add("visible");
    screen.querySelector("#important-links-back").textContent = backLabel();
    screen.querySelector("#important-links-title").textContent = t().title;
    const box = screen.querySelector("#important-links-content");
    box.innerHTML = '<p class="empty-state">…</p>';
    const data = await loadLinks();
    const items = data.links.filter(x => x && x.enabled !== false && safeHttps(x.urls?.[LANG()] || x.url));
    box.innerHTML = items.length ? items.sort((a,b)=>(a.order||0)-(b.order||0)).map(item => {
      const href = safeHttps(item.urls?.[LANG()] || item.url);
      const title = localized(item.title, item.id || "");
      return '<a class="bible-link important-link" href="'+esc(href)+'" target="_blank" rel="noopener noreferrer"><span>'+esc(title)+'</span><span aria-hidden="true">↗</span></a>';
    }).join("") : '<p class="empty-state">'+t().empty+'</p>';
  }
  window.openImportantLinks = openImportantLinks;

  const originalRender = window.render;
  if (typeof originalRender === "function") {
    window.render = function(...args) {
      const result = originalRender.apply(this,args);
      const cards = document.querySelectorAll("#cards-container .card");
      const card = cards[3];
      if (card) {
        const names = {ar:["روابط مهمّة","مواقع كنسية موثوقة"],fr:["Liens importants","Sites de référence de l’Église"],it:["Link importanti","Siti ecclesiastici di riferimento"],en:["Important Links","Trusted Church websites"]}[LANG()] || ["Important Links","Trusted Church websites"];
        const h=card.querySelector("h3"), p=card.querySelector("p");
        if(h)h.textContent=names[0]; if(p)p.textContent=names[1];
      }
      return result;
    };
  }
  const originalOpenFeature = window.openFeature;
  if (typeof originalOpenFeature === "function") {
    window.openFeature = function(index,...args) {
      if (index === 3) { openImportantLinks(); return; }
      return originalOpenFeature.call(this,index,...args);
    };
  }

  function pdfMarkup(documents) {
    const docs = Array.isArray(documents) ? documents : [];
    if (!docs.length) return "";
    return '<div class="parish-pdf-list" style="display:grid;gap:7px;margin-top:12px"><strong style="color:var(--gold-light)">'+esc(t().docs)+'</strong>'+
      docs.map(doc => {
        const href = safeHttps(doc?.url);
        if (!href) return "";
        const name = doc.name || doc.originalName || "document.pdf";
        return '<a class="bible-link parish-pdf-link" href="'+esc(href)+'" target="_blank" rel="noopener noreferrer" style="margin:0"><span>📄 '+esc(name)+'</span><span>'+esc(t().openPdf)+' ↗</span></a>';
      }).join("")+'</div>';
  }
  const originalRenderAnnouncements = window.renderAnnouncements;
  if (typeof originalRenderAnnouncements === "function") {
    window.renderAnnouncements = function(...args) {
      const result = originalRenderAnnouncements.apply(this,args);
      const entries = (typeof announcementsData !== "undefined" ? announcementsData?.announcements : null) || [];
      document.querySelectorAll("#announcements-content article").forEach((article,index) => {
        const html = pdfMarkup(entries[index]?.documents);
        if (html) article.insertAdjacentHTML("beforeend",html);
      });
      return result;
    };
  }

  let lifeAnnouncements = [];
  async function renderLifeAnnouncements() {
    const box=document.getElementById("parish-life-content");
    window.parishNotifications?.markSectionRead("announcements");
    const l=t();
    document.getElementById("parish-life-title").textContent = ({ar:"حياة الرعية ونشاطاتنا",fr:"Vie paroissiale et activités",it:"Vita parrocchiale e attività",en:"Parish Life and Activities"}[LANG()] || "Parish Life");
    document.getElementById("parish-life-back").textContent = ({ar:"رجوع",fr:"Retour",it:"Indietro",en:"Back"}[LANG()] || "Back");
    const tabLabels = ({ar:["المجموعات","النشاطات","الصور","الفيديوهات",l.announcementTab],fr:["Groupes","Activités","Photos","Vidéos",l.announcementTab],it:["Gruppi","Attività","Foto","Video",l.announcementTab],en:["Groups","Activities","Photos","Videos",l.announcementTab]}[LANG()] || ["Groups","Activities","Photos","Videos",l.announcementTab]);
    document.getElementById("parish-life-tabs").innerHTML = tabLabels.map((label,i)=>'<button type="button" class="feature-tab '+(i===4?"active":"")+'" data-life-tab="'+i+'">'+esc(label)+'</button>').join("");
    document.getElementById("parish-life-tabs").querySelectorAll("[data-life-tab]").forEach(btn=>btn.addEventListener("click",()=>window.selectParishLifeTab(Number(btn.dataset.lifeTab))));
    box.innerHTML='<p class="empty-state">…</p>';
    try {
      const cloud = await window.parishCms?.load("announcements");
      if (cloud && Array.isArray(cloud.announcements)) lifeAnnouncements = cloud.announcements;
      else {
        const response=await fetch("src/data/announcements.json",{cache:"no-store"});
        if(!response.ok)throw new Error("announcements unavailable");
        lifeAnnouncements=(await response.json()).announcements||[];
      }
      if(!lifeAnnouncements.length){box.innerHTML='<p class="empty-state">'+({ar:"لا توجد إعلانات منشورة حالياً.",fr:"Aucune annonce publiée pour le moment.",it:"Nessun avviso pubblicato al momento.",en:"There are no published announcements at the moment."}[LANG()]||"No announcements.")+'</p>';return;}
      box.innerHTML=lifeAnnouncements.map(item=>{
        const title=item["title"+LANG().toUpperCase()]||localized(item.title)||"";
        const body=item["body"+LANG().toUpperCase()]||localized(item.body)||"";
        const audio=(Array.isArray(item.voiceNotes)?item.voiceNotes:[]).map(v=>v?.url?'<audio controls preload="none" src="'+esc(v.url)+'" style="display:block;width:100%;margin:10px 0"></audio>':"").join("");
        return '<article class="schedule-entry"><h3 style="color:var(--gold-light)">'+esc(title)+'</h3><p style="margin-top:8px;line-height:1.8">'+esc(body)+'</p>'+audio+(item.date?'<small>'+esc(item.date)+'</small>':"")+pdfMarkup(item.documents)+'</article>';
      }).join("");
    } catch(error) {
      box.innerHTML='<p class="empty-state">'+({ar:"تعذّر تحميل الإعلانات حالياً.",fr:"Impossible de charger les annonces.",it:"Impossibile caricare gli avvisi.",en:"Unable to load announcements."}[LANG()]||"Unable to load announcements.")+'</p>';
    }
  }
  const originalRenderParishLife = window.renderParishLife;
  if (typeof originalRenderParishLife === "function") {
    window.renderParishLife = function(...args) {
      if (window.parishLifeTab === 4 || (typeof parishLifeTab !== "undefined" && parishLifeTab === 4)) {
        renderLifeAnnouncements(); return;
      }
      const result = originalRenderParishLife.apply(this,args);
      const keys=["groups","activities","galleries","videos"];
      const items=(window.parishLifeData?.[keys[window.parishLifeTab]] || (typeof parishLifeData!=="undefined" ? parishLifeData?.[keys[parishLifeTab]] : [] ) || []);
      document.querySelectorAll("#parish-life-content article").forEach((article,index)=>{
        const html=pdfMarkup(items[index]?.documents);
        if(html)article.insertAdjacentHTML("beforeend",html);
      });
      const tab=document.getElementById("parish-life-tabs");
      if(tab && !tab.querySelector('[data-life-tab="4"]')) {
        const label=t().announcementTab;
        const button=document.createElement("button");button.type="button";button.className="feature-tab";button.dataset.lifeTab="4";button.textContent=label;
        button.addEventListener("click",()=>window.selectParishLifeTab(4));tab.appendChild(button);
      }
      return result;
    };
  }
  const originalOpenNotificationSection = window.openNotificationSection;
  if (typeof originalOpenNotificationSection === "function") {
    window.openNotificationSection = function(section,...args) {
      if (section === "announcements") {
        document.querySelectorAll(".feature-screen.visible").forEach(node=>node.classList.remove("visible"));
        document.getElementById("home-view")?.classList.add("hidden");
        const nav=document.getElementById("bottom-nav");if(nav)nav.style.display="none";
        document.getElementById("parish-life-screen")?.classList.add("visible");
        if(typeof parishLifeTab!=="undefined")parishLifeTab=4;
        if(typeof loadParishLife==="function")loadParishLife();
        else renderLifeAnnouncements();
        return;
      }
      return originalOpenNotificationSection.call(this,section,...args);
    };
  }
  const originalSelectLifeTab = window.selectParishLifeTab;
  if (typeof originalSelectLifeTab === "function") {
    window.selectParishLifeTab = function(index,...args) {
      if(index===4) {
        if(typeof parishLifeTab!=="undefined") parishLifeTab=4;
        renderLifeAnnouncements(); return;
      }
      return originalSelectLifeTab.call(this,index,...args);
    };
  }

  async function uploadPdf(file, section, date) {
    if(!file || file.type!=="application/pdf" || file.size<=0 || file.size>25*1024*1024) {
      throw new Error("Choose a PDF file up to 25 MB.");
    }
    const uploaded = await window.parishAuth.uploadMedia(file,section,date||"","pdf");
    return {...uploaded,name:file.name,type:"pdf",mimeType:"application/pdf"};
  }
  function addPdfAdminControls(container, kind) {
    const editor=document.getElementById("parish-cms-editor");
    if(!container || !editor) return;
    let payload; try{payload=JSON.parse(editor.value||"{}");}catch{return;}
    if(kind==="announcements") {
      (payload.announcements||[]).forEach((item,index)=>{
        const block=document.createElement("div");block.style.cssText="display:grid;gap:6px;margin:8px 0;padding:10px;border:1px solid rgba(229,182,87,.35);border-radius:10px";
        const heading=document.createElement("strong");heading.textContent=t().docs;block.appendChild(heading);
        const existing=Array.isArray(item.documents)?item.documents:[];
        existing.forEach((doc,docIndex)=>{
          const row=document.createElement("div");row.style.cssText="display:flex;gap:8px;align-items:center;flex-wrap:wrap";
          const name=document.createElement("span");name.textContent=doc.name||"PDF";row.appendChild(name);
          const remove=document.createElement("button");remove.type="button";remove.className="feature-tab";remove.textContent=t().remove;
          remove.addEventListener("click",()=>{const p=JSON.parse(editor.value||"{}"),entry=p.announcements[index];const removed=(entry.documents||[]).splice(docIndex,1)[0];if(removed?.fileId)window.parishAuth.addPendingMediaDelete({fileId:removed.fileId,url:removed.url||""});editor.value=JSON.stringify(p,null,2);window.parishAuth.renderAnnouncementsAdmin();});
          row.appendChild(remove);block.appendChild(row);
        });
        const input=document.createElement("input");input.type="file";input.accept="application/pdf,.pdf";input.setAttribute("aria-label",t().addPdf);
        input.addEventListener("change",async()=>{const file=input.files?.[0];if(!file)return;try{window.parishAuth.status(t().uploading);const uploaded=await uploadPdf(file,"announcements",item.expiresOn||"");const p=JSON.parse(editor.value||"{}");p.announcements[index].documents=Array.isArray(p.announcements[index].documents)?p.announcements[index].documents:[];p.announcements[index].documents.push(uploaded);editor.value=JSON.stringify(p,null,2);window.parishAuth.renderAnnouncementsAdmin();window.parishAuth.status(t().uploaded);}catch(error){window.parishAuth.status(error.message||String(error),true);}finally{input.value="";}});
        const label=document.createElement("label");label.textContent=t().addPdf;label.appendChild(input);block.appendChild(label);
        const marker=container.querySelectorAll("[data-ann-delete]")[index];(marker?.parentElement||container).appendChild(block);
      });
    } else {
      let section="groups", id=null;
      try { const selection=window.parishAuth.getParishLifeAdminSelection(); section=selection.section; id=selection.id; } catch {}
      const item=(payload[section]||[]).find(x=>x.id===id);
      if(!item) return;
      const block=document.createElement("div");block.style.cssText="display:grid;gap:7px;margin-top:12px;padding:12px;border:1px solid rgba(229,182,87,.4);border-radius:10px";
      const heading=document.createElement("strong");heading.textContent=t().docs;block.appendChild(heading);
      (item.documents||[]).forEach((doc,docIndex)=>{
        const row=document.createElement("div");row.style.cssText="display:flex;gap:8px;align-items:center;flex-wrap:wrap";
        const name=document.createElement("span");name.textContent=doc.name||"PDF";row.appendChild(name);
        const remove=document.createElement("button");remove.type="button";remove.className="feature-tab";remove.textContent=t().remove;
        remove.addEventListener("click",()=>{const p=JSON.parse(editor.value||"{}"),entry=(p[section]||[]).find(x=>x.id===id);const removed=(entry.documents||[]).splice(docIndex,1)[0];if(removed?.fileId)window.parishAuth.addPendingMediaDelete({fileId:removed.fileId,url:removed.url||""});editor.value=JSON.stringify(p,null,2);window.parishAuth.renderParishLifeAdmin();});
        row.appendChild(remove);block.appendChild(row);
      });
      const input=document.createElement("input");input.type="file";input.accept="application/pdf,.pdf";input.setAttribute("aria-label",t().addPdf);
      input.addEventListener("change",async()=>{const file=input.files?.[0];if(!file)return;try{window.parishAuth.status(t().uploading);const uploaded=await uploadPdf(file,"parish-life",item.date||item.startDate||"");const p=JSON.parse(editor.value||"{}"),entry=(p[section]||[]).find(x=>x.id===id);entry.documents=Array.isArray(entry.documents)?entry.documents:[];entry.documents.push(uploaded);editor.value=JSON.stringify(p,null,2);window.parishAuth.renderParishLifeAdmin();window.parishAuth.status(t().uploaded);}catch(error){window.parishAuth.status(error.message||String(error),true);}finally{input.value="";}});
      const label=document.createElement("label");label.textContent=t().addPdf;label.appendChild(input);block.appendChild(label);container.appendChild(block);
    }
  }
  window.parishPdfFeature={
    afterRenderAnnouncementsAdmin(){addPdfAdminControls(document.getElementById("mass-admin-panel"),"announcements");},
    afterRenderParishLifeAdmin(){addPdfAdminControls(document.getElementById("mass-admin-panel"),"parishLife");}
  };

  function renderImportantLinksAdmin() {
    const panel=document.getElementById("mass-admin-panel");
    const editor=document.getElementById("parish-cms-editor");
    if(!panel||!editor)return;
    let payload;
    try{payload=JSON.parse(editor.value||"{}");}catch{return;}
    if(!payload||typeof payload!=="object"||Array.isArray(payload))payload={};
    if(!Array.isArray(payload.links))payload.links=[];
    linksPayload=payload;
    const languageNames={ar:"العربية",fr:"Français",it:"Italiano",en:"English"};
    const labels={
      ar:{heading:"إدارة الروابط المهمة",hint:"أضف روابط المواقع التي ستظهر للمستخدمين. أدخل عنواناً ورابطاً لكل لغة، ثم اضغط «حفظ التغييرات».",add:"إضافة رابط",remove:"حذف",up:"أعلى",down:"أسفل",enabled:"ظاهر للمستخدمين",title:"اسم الرابط",url:"رابط الموقع",bad:"يجب إدخال عنوان ورابط HTTPS صحيح لكل لغة."},
      fr:{heading:"Gérer les liens importants",hint:"Ajoutez les sites qui seront visibles par les utilisateurs. Saisissez un titre et une adresse pour chaque langue, puis enregistrez.",add:"Ajouter un lien",remove:"Supprimer",up:"Monter",down:"Descendre",enabled:"Visible pour les utilisateurs",title:"Titre du lien",url:"Adresse du site",bad:"Un titre et une adresse HTTPS valide sont requis dans chaque langue."},
      it:{heading:"Gestisci i link importanti",hint:"Aggiungi i siti visibili agli utenti. Inserisci un titolo e un indirizzo per ogni lingua, poi salva.",add:"Aggiungi link",remove:"Elimina",up:"Sposta su",down:"Sposta giù",enabled:"Visibile agli utenti",title:"Titolo del link",url:"Indirizzo del sito",bad:"Inserisci un titolo e un indirizzo HTTPS valido per ogni lingua."},
      en:{heading:"Manage Important Links",hint:"Add websites that users can open. Enter a title and URL for each language, then select Save Changes.",add:"Add link",remove:"Delete",up:"Move up",down:"Move down",enabled:"Visible to users",title:"Link title",url:"Website URL",bad:"Enter a title and valid HTTPS URL for all four languages."}
    }[LANG()]||{heading:"Manage Important Links",hint:"Add links in all four languages.",add:"Add link",remove:"Delete",up:"Move up",down:"Move down",enabled:"Visible to users",title:"Link title",url:"Website URL",bad:"Enter valid HTTPS links in all four languages."};
    const draw=()=>{
      panel.innerHTML='<h3 style="color:var(--gold-light)">'+esc(labels.heading)+'</h3><p>'+esc(labels.hint)+'</p>'+
        payload.links.map((item,index)=>{
          const fields=["ar","fr","it","en"].map(code=>
            '<label style="display:block;margin:8px 0">'+esc(languageNames[code])+' · '+esc(labels.title)+
            '<input data-li="'+index+'" data-lfield="title" data-lcode="'+code+'" value="'+esc(item.title?.[code]||"")+'" style="width:100%;padding:9px"></label>'+
            '<label style="display:block;margin:8px 0">'+esc(languageNames[code])+' · '+esc(labels.url)+
            '<input data-li="'+index+'" data-lfield="url" data-lcode="'+code+'" value="'+esc(item.urls?.[code]||"")+'" dir="ltr" inputmode="url" style="width:100%;padding:9px"></label>'
          ).join("");
          return '<article class="schedule-entry" style="margin:10px 0;padding:12px"><strong>'+esc(item.id||("Link "+(index+1)))+'</strong>'+fields+
            '<label style="display:flex;gap:8px;align-items:center;margin:8px 0"><input type="checkbox" data-lenabled="'+index+'" '+(item.enabled!==false?"checked":"")+'> '+esc(labels.enabled)+'</label>'+
            '<div style="display:flex;gap:8px;flex-wrap:wrap"><button type="button" class="feature-tab" data-lup="'+index+'" '+(index===0?"disabled":"")+'>'+esc(labels.up)+'</button><button type="button" class="feature-tab" data-ldown="'+index+'" '+(index===payload.links.length-1?"disabled":"")+'>'+esc(labels.down)+'</button><button type="button" class="feature-tab" data-lremove="'+index+'">'+esc(labels.remove)+'</button></div></article>';
        }).join("")+
        '<button type="button" class="feature-tab" id="important-links-add">'+esc(labels.add)+'</button>';
      panel.style.display="block";editor.style.display="none";
      panel.querySelectorAll("[data-li]").forEach(input=>input.addEventListener("input",()=>{
        const item=payload.links[Number(input.dataset.li)],code=input.dataset.lcode;
        const field=input.dataset.lfield==="title"?"title":"urls";
        item[field]=item[field]||{};item[field][code]=input.value;
        editor.value=JSON.stringify(payload,null,2);
      }));
      panel.querySelectorAll("[data-lenabled]").forEach(input=>input.addEventListener("change",()=>{
        payload.links[Number(input.dataset.lenabled)].enabled=input.checked;editor.value=JSON.stringify(payload,null,2);
      }));
      panel.querySelectorAll("[data-lremove]").forEach(button=>button.addEventListener("click",()=>{
        payload.links.splice(Number(button.dataset.lremove),1);payload.links.forEach((item,i)=>item.order=i+1);editor.value=JSON.stringify(payload,null,2);draw();
      }));
      panel.querySelectorAll("[data-lup],[data-ldown]").forEach(button=>button.addEventListener("click",()=>{
        const i=Number(button.dataset.lup??button.dataset.ldown),j=button.dataset.lup!==undefined?i-1:i+1;
        if(j<0||j>=payload.links.length)return;
        [payload.links[i],payload.links[j]]=[payload.links[j],payload.links[i]];
        payload.links.forEach((item,k)=>item.order=k+1);editor.value=JSON.stringify(payload,null,2);draw();
      }));
      panel.querySelector("#important-links-add").addEventListener("click",()=>{
        payload.links.push({id:"link-"+Date.now(),title:{ar:"",fr:"",it:"",en:""},urls:{ar:"",fr:"",it:"",en:""},enabled:true,order:payload.links.length+1});
        editor.value=JSON.stringify(payload,null,2);draw();
      });
    };
    draw();
  }
  window.renderImportantLinksAdmin=renderImportantLinksAdmin;
  document.addEventListener("click",event=>{
    const link=event.target.closest("a.important-link,a.parish-pdf-link");
    if(!link)return;
    const href=safeHttps(link.href);if(!href){event.preventDefault();return;}
    if(window.ReactNativeWebView?.postMessage){event.preventDefault();window.ReactNativeWebView.postMessage(JSON.stringify({type:"OPEN_EXTERNAL_URL",url:href}));}
  });
  if (typeof window.render === "function") window.render();
})();
}, {once:true});