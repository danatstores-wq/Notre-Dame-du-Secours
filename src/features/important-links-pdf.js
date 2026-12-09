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
  const esc = value => String(value ?? "").replace(/[&<>"']/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
  const localized = (value, fallback="") => typeof value === "string" ? value : value?.[LANG()] || value?.en || fallback;
  const safeHttps = value => { try { const u = new URL(String(value||"")); return u.protocol === "https:" && !u.username && !u.password ? u.href : ""; } catch { return ""; } };

  let linksPayload = null;
  async function loadLinks() {
    try {
      const cloud = await window.parishCms?.load("importantLinks");
      if (cloud && Array.isArray(cloud.links)) linksPayload = cloud;
      else {
        const response = await fetch("src/data/important-links.json", {cache:"no-store"});
        if (!response.ok) throw new Error("links unavailable");
        linksPayload = await response.json();
      }
      if (!Array.isArray(linksPayload.links)) linksPayload.links = [];
      return linksPayload;
    } catch (error) {
      linksPayload = {version:1,languages:["ar","fr","it","en"],links:[]};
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
    screen.innerHTML = '<div class="screen-heading"><button class="back-btn" id="important-links-back" type="button">←</button><h2 id="important-links-title"></h2></div><div class="feature-content" id="important-links-content"></div>';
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
    const uploaded = await uploadParishMedia(file,section,date||"","pdf");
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
          remove.addEventListener("click",()=>{const p=JSON.parse(editor.value||"{}"),entry=p.announcements[index];const removed=(entry.documents||[]).splice(docIndex,1)[0];if(removed?.fileId)pendingMediaDeletes.push({fileId:removed.fileId,url:removed.url||""});editor.value=JSON.stringify(p,null,2);renderAnnouncementsAdmin();});
          row.appendChild(remove);block.appendChild(row);
        });
        const input=document.createElement("input");input.type="file";input.accept="application/pdf,.pdf";input.setAttribute("aria-label",t().addPdf);
        input.addEventListener("change",async()=>{const file=input.files?.[0];if(!file)return;try{status(t().uploading);const uploaded=await uploadPdf(file,"announcements",item.expiresOn||"");const p=JSON.parse(editor.value||"{}");p.announcements[index].documents=Array.isArray(p.announcements[index].documents)?p.announcements[index].documents:[];p.announcements[index].documents.push(uploaded);editor.value=JSON.stringify(p,null,2);renderAnnouncementsAdmin();status(t().uploaded);}catch(error){status(error.message||String(error),true);}finally{input.value="";}});
        const label=document.createElement("label");label.textContent=t().addPdf;label.appendChild(input);block.appendChild(label);
        const marker=container.querySelectorAll("[data-ann-delete]")[index];(marker?.parentElement||container).appendChild(block);
      });
    } else {
      let section="groups", id=null;
      try { section=adminParishLifeSection; id=adminParishLifeId; } catch {}
      const item=(payload[section]||[]).find(x=>x.id===id);
      if(!item) return;
      const block=document.createElement("div");block.style.cssText="display:grid;gap:7px;margin-top:12px;padding:12px;border:1px solid rgba(229,182,87,.4);border-radius:10px";
      const heading=document.createElement("strong");heading.textContent=t().docs;block.appendChild(heading);
      (item.documents||[]).forEach((doc,docIndex)=>{
        const row=document.createElement("div");row.style.cssText="display:flex;gap:8px;align-items:center;flex-wrap:wrap";
        const name=document.createElement("span");name.textContent=doc.name||"PDF";row.appendChild(name);
        const remove=document.createElement("button");remove.type="button";remove.className="feature-tab";remove.textContent=t().remove;
        remove.addEventListener("click",()=>{const p=JSON.parse(editor.value||"{}"),entry=(p[section]||[]).find(x=>x.id===id);const removed=(entry.documents||[]).splice(docIndex,1)[0];if(removed?.fileId)pendingMediaDeletes.push({fileId:removed.fileId,url:removed.url||""});editor.value=JSON.stringify(p,null,2);renderParishLifeAdmin();});
        row.appendChild(remove);block.appendChild(row);
      });
      const input=document.createElement("input");input.type="file";input.accept="application/pdf,.pdf";input.setAttribute("aria-label",t().addPdf);
      input.addEventListener("change",async()=>{const file=input.files?.[0];if(!file)return;try{status(t().uploading);const uploaded=await uploadPdf(file,"parish-life",item.date||item.startDate||"");const p=JSON.parse(editor.value||"{}"),entry=(p[section]||[]).find(x=>x.id===id);entry.documents=Array.isArray(entry.documents)?entry.documents:[];entry.documents.push(uploaded);editor.value=JSON.stringify(p,null,2);renderParishLifeAdmin();status(t().uploaded);}catch(error){status(error.message||String(error),true);}finally{input.value="";}});
      const label=document.createElement("label");label.textContent=t().addPdf;label.appendChild(input);block.appendChild(label);container.appendChild(block);
    }
  }
  const oldAnnAdmin=window.renderAnnouncementsAdmin;
  if(typeof oldAnnAdmin==="function") window.renderAnnouncementsAdmin=function(...args){const result=oldAnnAdmin.apply(this,args);addPdfAdminControls(document.getElementById("mass-admin-panel"),"announcements");return result;};
  const oldLifeAdmin=window.renderParishLifeAdmin;
  if(typeof oldLifeAdmin==="function") window.renderParishLifeAdmin=function(...args){const result=oldLifeAdmin.apply(this,args);addPdfAdminControls(document.getElementById("mass-admin-panel"),"parishLife");return result;};

  function renderImportantLinksAdmin() {
    const root=document.getElementById("profile-content");
    if(!root || !isAdmin(currentUser)) return;
    if(root.querySelector("#important-links-admin")) return;
    const section=document.createElement("section");section.id="important-links-admin";section.className="schedule-entry";section.style.marginTop="16px";
    section.innerHTML='<h3 style="color:var(--gold-light)">'+esc(t().title)+'</h3><p style="margin:6px 0 12px">'+esc(({ar:"أضف الروابط التي ستظهر لجميع أبناء الرعية.",fr:"Ajoutez les liens qui seront visibles par tous les paroissiens.",it:"Aggiungi i link visibili a tutti i parrocchiani.",en:"Add links that will be visible to all parishioners."}[LANG()]||"Manage links"))+'</p><div id="important-links-admin-list"></div><button type="button" class="feature-tab" id="important-links-add">'+esc(t().add)+'</button><button type="button" class="feature-tab" id="important-links-save" style="margin-inline-start:8px">'+esc(t().save)+'</button>';
    root.appendChild(section);
    const list=section.querySelector("#important-links-admin-list");
    const draw=()=>{
      list.innerHTML=(linksPayload?.links||[]).map((item,index)=>{
        const names=["ar","fr","it","en"].map(code=>'<label style="display:block;margin:8px 0">'+esc(({ar:"العربية",fr:"Français",it:"Italiano",en:"English"}[code]))+' · '+esc(t().titleField)+'<input data-link-index="'+index+'" data-link-title="'+code+'" value="'+esc(item.title?.[code]||"")+'" style="width:100%;padding:9px"></label>').join("");
        const urls=["ar","fr","it","en"].map(code=>'<label style="display:block;margin:8px 0">'+esc(({ar:"العربية",fr:"Français",it:"Italiano",en:"English"}[code]))+' · '+esc(t().urlField)+'<input data-link-index="'+index+'" data-link-url="'+code+'" value="'+esc(item.urls?.[code]||"")+'" dir="ltr" style="width:100%;padding:9px"></label>').join("");
        return '<article class="schedule-entry"><strong>'+esc(item.id||("Link "+(index+1)))+'</strong>'+names+urls+'<div style="display:flex;gap:8px;flex-wrap:wrap"><button type="button" class="feature-tab" data-link-up="'+index+'" '+(index===0?"disabled":"")+ '>↑</button><button type="button" class="feature-tab" data-link-down="'+index+'" '+(index===linksPayload.links.length-1?"disabled":"")+ '>↓</button><button type="button" class="feature-tab" data-link-remove="'+index+'">'+esc(t().remove)+'</button></div></article>';
      }).join("");
      list.querySelectorAll("[data-link-index]").forEach(input=>input.addEventListener("input",()=>{const item=linksPayload.links[Number(input.dataset.linkIndex)];const key=input.dataset.linkTitle?"title":"urls",code=input.dataset.linkTitle||input.dataset.linkUrl;item[key]=item[key]||{};item[key][code]=input.value;}));
      list.querySelectorAll("[data-link-remove]").forEach(button=>button.addEventListener("click",()=>{linksPayload.links.splice(Number(button.dataset.linkRemove),1);draw();}));
      list.querySelectorAll("[data-link-up]").forEach(button=>button.addEventListener("click",()=>{const i=Number(button.dataset.linkUp);if(i>0){[linksPayload.links[i-1],linksPayload.links[i]]=[linksPayload.links[i],linksPayload.links[i-1]];linksPayload.links.forEach((item,index)=>item.order=index+1);draw();}}));
      list.querySelectorAll("[data-link-down]").forEach(button=>button.addEventListener("click",()=>{const i=Number(button.dataset.linkDown);if(i<linksPayload.links.length-1){[linksPayload.links[i+1],linksPayload.links[i]]=[linksPayload.links[i],linksPayload.links[i+1]];linksPayload.links.forEach((item,index)=>item.order=index+1);draw();}}));
    };
    loadLinks().then(draw);
    section.querySelector("#important-links-add").addEventListener("click",()=>{linksPayload.links.push({id:"link-"+Date.now(),title:{ar:"",fr:"",it:"",en:""},urls:{ar:"",fr:"",it:"",en:""},enabled:true,order:linksPayload.links.length+1});draw();});
    section.querySelector("#important-links-save").addEventListener("click",async()=>{
      try{
        await currentUser.reload();currentUser=auth.currentUser;
        if(!isAdmin(currentUser))throw new Error("Only the verified parish priest can manage links.");
        for(const item of linksPayload.links) for(const code of ["ar","fr","it","en"]) if(!safeHttps(item.urls?.[code])) throw new Error("Every link needs a valid HTTPS URL in all four languages.");
        await setDoc(doc(db,"siteContent","importantLinks"),{payload:linksPayload,updatedAt:serverTimestamp(),updatedBy:currentUser.email});
        window.parishCms?.invalidate("importantLinks");
        status(t().linksSaved);
      }catch(error){status(error.message||String(error),true);}
    });
  }
  const oldProfileShell=window.profileShell;
  if(typeof oldProfileShell==="function") window.profileShell=function(...args){const result=oldProfileShell.apply(this,args);renderImportantLinksAdmin();return result;};
  document.addEventListener("click",event=>{
    const link=event.target.closest("a.important-link,a.parish-pdf-link");
    if(!link)return;
    const href=safeHttps(link.href);if(!href){event.preventDefault();return;}
    if(window.ReactNativeWebView?.postMessage){event.preventDefault();window.ReactNativeWebView.postMessage(JSON.stringify({type:"OPEN_EXTERNAL_URL",url:href}));}
  });
  if (typeof window.render === "function") window.render();
})();