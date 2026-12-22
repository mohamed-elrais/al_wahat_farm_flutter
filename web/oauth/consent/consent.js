// Consent page logic (see index.html). Signs in with its own session kept in
// sessionStorage under its own key, so it never touches the app's session.
(function () {
  'use strict';

  var arabic = /^ar\b/i.test(navigator.language || '');
  var TEXT = arabic
    ? {
        title: 'ربط تطبيق بمزرعة الواحة',
        loading: 'جارٍ التحميل…',
        signInIntro: 'سجّل الدخول بحساب مزرعة الواحة للمتابعة.',
        email: 'البريد الإلكتروني',
        password: 'كلمة المرور',
        signIn: 'تسجيل الدخول',
        intro: function (name) {
          return 'يطلب ' + name + ' الوصول إلى مزرعة الواحة باسمك.';
        },
        app: 'التطبيق',
        returnsTo: 'يعود إلى',
        account: 'الحساب',
        scope:
          'سيتمكن من قراءة ما تراه في التطبيق وتنفيذ ما يسمح به دورك، مثل إنشاء المهام والإبلاغ عن المشكلات. لا يمكنه حذف أي شيء.',
        warning: 'وافق فقط إذا كنت قد بدأت الربط من Claude الآن وكان العنوان أعلاه هو المتوقع.',
        approve: 'موافقة',
        deny: 'رفض',
        switchAccount: 'استخدام حساب آخر',
        approved: 'تمت الموافقة. جارٍ العودة إلى التطبيق…',
        denied: 'تم الرفض. جارٍ العودة إلى التطبيق…',
        noRequest: 'هذا الرابط لا يحتوي على طلب ربط. ابدأ الربط من التطبيق مرة أخرى.',
        notConfigured: 'الصفحة غير مهيأة. تواصل مع مالك المزرعة.',
        failed: 'تعذّر إكمال الطلب: ',
      }
    : {
        title: 'Connect an app to Al Wahat Farm',
        loading: 'Loading…',
        signInIntro: 'Sign in with your Al Wahat Farm account to continue.',
        email: 'Email',
        password: 'Password',
        signIn: 'Sign in',
        intro: function (name) {
          return name + ' wants to use Al Wahat Farm as you.';
        },
        app: 'App',
        returnsTo: 'Returns to',
        account: 'Account',
        scope:
          'It can read what you see in the app and do what your role allows, such as creating tasks and reporting issues. It can never delete anything.',
        warning:
          'Approve only if you just started connecting from Claude and the address above is the one you expect.',
        approve: 'Approve',
        deny: 'Deny',
        switchAccount: 'Use another account',
        approved: 'Approved. Returning to the app…',
        denied: 'Denied. Returning to the app…',
        noRequest: 'This link has no connection request. Start connecting from the app again.',
        notConfigured: 'This page is not set up. Please tell the farm owner.',
        failed: 'The request could not be completed: ',
      };

  function el(id) {
    return document.getElementById(id);
  }
  function show(id) {
    ['loading', 'sign-in', 'consent', 'done'].forEach(function (section) {
      el(section).hidden = section !== id;
    });
  }
  function fail(message) {
    el('error').textContent = message;
    el('error').hidden = false;
  }
  function clearError() {
    el('error').hidden = true;
  }

  if (arabic) {
    document.documentElement.lang = 'ar';
    document.documentElement.dir = 'rtl';
  }
  document.title = TEXT.title;
  el('title').textContent = TEXT.title;
  el('loading-text').textContent = TEXT.loading;
  el('sign-in-intro').textContent = TEXT.signInIntro;
  el('email-label').textContent = TEXT.email;
  el('password-label').textContent = TEXT.password;
  el('sign-in-button').textContent = TEXT.signIn;
  el('app-label').textContent = TEXT.app;
  el('return-label').textContent = TEXT.returnsTo;
  el('account-label').textContent = TEXT.account;
  el('consent-scope').textContent = TEXT.scope;
  el('consent-warning').textContent = TEXT.warning;
  el('approve').textContent = TEXT.approve;
  el('deny').textContent = TEXT.deny;
  el('switch-account').textContent = TEXT.switchAccount;

  var config = window.AL_WAHAT_CONSENT_CONFIG || {};
  if (!window.supabase || !config.supabaseUrl || !config.supabaseAnonKey) {
    show('done');
    fail(TEXT.notConfigured);
    return;
  }
  var authorizationId = new URLSearchParams(window.location.search).get('authorization_id');
  if (!authorizationId) {
    show('done');
    fail(TEXT.noRequest);
    return;
  }

  var client = window.supabase.createClient(config.supabaseUrl, config.supabaseAnonKey, {
    auth: {
      storage: window.sessionStorage,
      storageKey: 'al-wahat-oauth-consent',
      persistSession: true,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  });

  // Only an https address (or a local one for testing) is followed.
  function go(url) {
    var target;
    try {
      target = new URL(url);
    } catch (e) {
      fail(TEXT.failed + 'bad redirect');
      return;
    }
    var local = target.hostname === 'localhost' || target.hostname === '127.0.0.1';
    if (target.protocol !== 'https:' && !(local && target.protocol === 'http:')) {
      fail(TEXT.failed + 'bad redirect');
      return;
    }
    window.location.assign(target.href);
  }

  function hostOf(url) {
    try {
      return new URL(url).host;
    } catch (e) {
      return url || '';
    }
  }

  async function loadRequest() {
    show('loading');
    clearError();
    var sessionResult = await client.auth.getSession();
    if (!sessionResult.data.session) {
      show('sign-in');
      return;
    }
    var result = await client.auth.oauth.getAuthorizationDetails(authorizationId);
    if (result.error) {
      show('consent');
      el('approve').disabled = true;
      fail(TEXT.failed + result.error.message);
      return;
    }
    var data = result.data;
    if (!data.authorization_id && data.redirect_url) {
      // Already approved before: Supabase sends us straight back.
      await client.auth.signOut({ scope: 'local' });
      show('done');
      el('done-text').textContent = TEXT.approved;
      go(data.redirect_url);
      return;
    }
    var name = (data.client && data.client.name) || (data.client && data.client.id) || '?';
    el('consent-intro').textContent = TEXT.intro(name);
    el('client-name').textContent = name;
    el('redirect-host').textContent = hostOf(data.redirect_uri);
    el('user-email').textContent = (data.user && data.user.email) || '';
    show('consent');
  }

  async function decide(approve) {
    el('approve').disabled = true;
    el('deny').disabled = true;
    clearError();
    var call = approve
      ? client.auth.oauth.approveAuthorization(authorizationId, { skipBrowserRedirect: true })
      : client.auth.oauth.denyAuthorization(authorizationId, { skipBrowserRedirect: true });
    var result = await call;
    if (result.error || !result.data || !result.data.redirect_url) {
      el('approve').disabled = false;
      el('deny').disabled = false;
      fail(TEXT.failed + (result.error ? result.error.message : 'no redirect'));
      return;
    }
    // The consent page's own session is not needed any more.
    await client.auth.signOut({ scope: 'local' });
    show('done');
    el('done-text').textContent = approve ? TEXT.approved : TEXT.denied;
    go(result.data.redirect_url);
  }

  el('sign-in').addEventListener('submit', async function (event) {
    event.preventDefault();
    clearError();
    el('sign-in-button').disabled = true;
    var result = await client.auth.signInWithPassword({
      email: el('email').value.trim(),
      password: el('password').value,
    });
    el('sign-in-button').disabled = false;
    el('password').value = '';
    if (result.error) {
      fail(TEXT.failed + result.error.message);
      return;
    }
    loadRequest().catch(function (error) {
      fail(TEXT.failed + error.message);
    });
  });
  el('approve').addEventListener('click', function () {
    decide(true).catch(function (error) {
      fail(TEXT.failed + error.message);
    });
  });
  el('deny').addEventListener('click', function () {
    decide(false).catch(function (error) {
      fail(TEXT.failed + error.message);
    });
  });
  el('switch-account').addEventListener('click', async function (event) {
    event.preventDefault();
    await client.auth.signOut({ scope: 'local' });
    show('sign-in');
  });

  loadRequest().catch(function (error) {
    show('done');
    fail(TEXT.failed + error.message);
  });
})();
