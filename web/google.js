// El botón oficial de Google, para la portada del juego y para entrar.html. Google firma quién ha entrado y esta página se lo pasa al
// servidor del juego junto con el vale. Aquí no se guarda nada ni se mira quién es.
window.botonGoogle = async (caja, api, vale, di) => {
	const cae = t => { di(t, 'mal'); return false; };
	let id;
	try { id = (await (await fetch(api + '/')).json()).google; } catch { return cae('No se ha podido llegar al servidor del juego. Comprueba la conexión.'); }
	if (!id) return cae('Entrar con Google no está disponible ahora mismo.');
	if (!window.google?.accounts?.id) {
		const bien = await new Promise(r => { const s = document.createElement('script'); s.src = 'https://accounts.google.com/gsi/client'; s.async = true; s.onload = () => r(true); s.onerror = () => r(false); document.head.append(s); });
		if (!bien || !window.google?.accounts?.id) return cae('No se ha podido cargar el botón de Google. Si usas un bloqueador, permite accounts.google.com en esta página.');
	}
	google.accounts.id.initialize({ client_id: id, nonce: vale, ux_mode: 'popup', context: 'use', auto_select: false, itp_support: true, callback: async r => {
		di('Comprobando…', '');
		for (let k = 0; ; k++) {
			try {
				const q = await fetch(api + '/google/entrega', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ token: r.credential, vale }) });
				if (q.ok) return di('', 'hecho');
				const e = (await q.json().catch(() => ({}))).error;
				if (q.status < 500 && q.status !== 429) return cae(e || 'El servidor no ha aceptado la entrada.');
			} catch { }
			if (k >= 3) return cae('No se ha podido llegar al servidor del juego. Pulsa otra vez el botón.');
			await new Promise(z => setTimeout(z, 1000 * 2 ** k));
		}
	} });
	caja.replaceChildren();
	google.accounts.id.renderButton(caja, { type: 'standard', theme: 'outline', size: 'large', text: 'continue_with', shape: 'rectangular', logo_alignment: 'left', width: 300, locale: window.IDIOMA ? IDIOMA.lengua.replace('zh_hant', 'zh-TW') : 'es' });
	return true;
};
