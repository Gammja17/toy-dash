// Google sign-in, cloud save, play events and ratings for the web build.
// src/online.gd runs this text only on the web and only when online.json holds a config.
// Every call fails quietly: the game never waits on the network.
(function () {
	if (window.toyOnline) return
	const SDK = 'https://www.gstatic.com/firebasejs/13.5.0/'
	const state = { ready: false, failed: '', user: null, events: [] }
	let app = null, auth = null, authApi = null, db = null, dbApi = null, analytics = null, analyticsApi = null
	let consent = true
	const tell = (kind, more) => state.events.push(Object.assign({ kind }, more || {}))
	const quiet = (p) => p.catch((e) => { tell('error', { code: String((e && e.code) || e) }) })

	async function firestore() {
		if (db) return db
		dbApi = await import(SDK + 'firebase-firestore.js')
		db = dbApi.getFirestore(app)
		return db
	}

	async function startAnalytics() {
		if (analytics || !consent || !app) return
		analyticsApi = await import(SDK + 'firebase-analytics.js')
		if (!(await analyticsApi.isSupported())) return
		analytics = analyticsApi.getAnalytics(app)
	}

	window.toyOnline = {
		start(configText, wantConsent) {
			consent = !!wantConsent
			quiet((async () => {
				const config = JSON.parse(configText)
				const core = await import(SDK + 'firebase-app.js')
				app = core.initializeApp(config)
				authApi = await import(SDK + 'firebase-auth.js')
				auth = authApi.getAuth(app)
				auth.languageCode = 'ko'
				authApi.onAuthStateChanged(auth, (u) => {
					state.user = u ? { uid: u.uid, name: u.displayName || '' } : null
					tell('user')
				})
				// Finishes a sign-in that had to leave the page.
				authApi.getRedirectResult(auth).catch((e) => tell('error', { code: String(e.code || e) }))
				state.ready = true
				tell('ready')
				await startAnalytics()
			})())
		},

		// Godot reads the state and the events since the last call.
		poll() {
			const out = JSON.stringify({ ready: state.ready, user: state.user, events: state.events })
			state.events = []
			return out
		},

		signIn() {
			if (!auth) return
			const provider = new authApi.GoogleAuthProvider()
			provider.setCustomParameters({ prompt: 'select_account' })
			authApi.signInWithPopup(auth, provider).catch((e) => {
				const code = String(e.code || e)
				// Phones and strict browsers block the popup: go to Google and come back instead.
				if (code === 'auth/popup-blocked' || code === 'auth/operation-not-supported-in-this-environment')
					quiet(authApi.signInWithRedirect(auth, provider))
				else tell('error', { code })
			})
		},

		signOut() {
			if (auth) quiet(authApi.signOut(auth))
		},

		setConsent(on) {
			consent = !!on
			if (analytics) analyticsApi.setAnalyticsCollectionEnabled(analytics, consent)
			else if (consent) quiet(startAnalytics())
		},

		log(name, paramsText) {
			if (!analytics || !consent) return
			try { analyticsApi.logEvent(analytics, name, JSON.parse(paramsText)) } catch (e) { }
		},

		save(saveText) {
			const u = auth && auth.currentUser
			if (!u) return
			quiet((async () => {
				await firestore()
				await dbApi.setDoc(dbApi.doc(db, 'users', u.uid), { save: saveText, at: Date.now(), by: dbApi.serverTimestamp() })
				tell('saved')
			})())
		},

		load() {
			const u = auth && auth.currentUser
			if (!u) return
			quiet((async () => {
				await firestore()
				const snap = await dbApi.getDoc(dbApi.doc(db, 'users', u.uid))
				const d = snap.exists() ? snap.data() : {}
				tell('cloud', { uid: u.uid, save: typeof d.save === 'string' ? d.save : '', at: typeof d.at === 'number' ? d.at : 0 })
			})())
		},

		feedback(text) {
			quiet((async () => {
				const f = JSON.parse(text)
				const u = auth && auth.currentUser
				await firestore()
				await dbApi.addDoc(dbApi.collection(db, 'feedback'), {
					stars: f.stars, text: f.text, version: f.version, hero: f.hero, wave: f.wave,
					uid: u ? u.uid : '', at: dbApi.serverTimestamp(),
				})
				tell('feedback')
			})())
		},
	}
})()
