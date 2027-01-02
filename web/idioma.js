// Idioma de las páginas del juego: el que se eligió dentro (lo deja apuntado aquí) o, si no, el del navegador. Los textos salen de las
// mismas traducciones que el juego; los pone tools/web_pack.py.
window.IDIOMA = (() => {
	const claves = /*CLAVES*/[], textos = /*TEXTOS*/{}, huellas = /*HUELLAS*/{};
	const hay = c => c === 'es' || c in textos;
	const del = l => {      // igual que Loc.of_device() en el juego
		l = String(l || ''); const c = l.slice(0, 2).toLowerCase();
		if (c === 'zh') return /hant|tw|hk|mo/i.test(l) ? 'zh_hant' : 'zh';
		return { nb: 'no', nn: 'no', in: 'id', bs: 'hr', sr: 'hr', mo: 'ro' }[c] || c;
	};
	let c = ''; try { c = localStorage.getItem('vertice_idioma') || ''; } catch { }
	if (!hay(c)) c = del(navigator.language);
	const lengua = hay(c) ? c : ('en' in textos ? 'en' : 'es'), mios = textos[lengua] || [];
	const T = (s, ...a) => { const i = claves.indexOf(s); let t = i >= 0 && mios[i] || s, n = 0; return t.replace(/%(?:(\d)\$)?s/g, (_, k) => a[k ? k - 1 : n++]); };
	return { lengua, T, pagina() {
		document.documentElement.lang = lengua.replace('zh_hant', 'zh-Hant');
		if (lengua === 'es') return;
		const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT), l = []; while (w.nextNode()) l.push(w.currentNode);
		for (const n of l) { const s = n.data.trim(); if (claves.includes(s)) n.data = n.data.replace(s, () => T(s)); }
	}, async paquete() {      // los textos y la letra que necesita el juego; el español y el inglés ya van dentro
		if (!(lengua in huellas)) return null;
		try { const r = await fetch(`datos/idiomas/${lengua}.pck?v=${huellas[lengua]}`); return r.ok ? new Uint8Array(await r.arrayBuffer()) : null; } catch { return null; }
	} };
})();
