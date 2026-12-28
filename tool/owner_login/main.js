// الدخول بحساب Google، للمالك ولحفظ الأوراق. يُبنى إلى web/owner_login.js:
//   npm i firebase@13.5.1 esbuild
//   npx esbuild main.js --bundle --minify --format=iife --outfile=../../web/owner_login.js
import { initializeApp } from 'firebase/app';
import {
  GoogleAuthProvider, browserPopupRedirectResolver, inMemoryPersistence,
  initializeAuth, signInWithPopup,
} from 'firebase/auth';

const app = initializeApp({
  apiKey: 'AIzaSyBQSvyxLNclAtx8R_cMzzvDUgKo12P-Vwo',
  authDomain: 'waraqati-ea6bc.firebaseapp.com',
  projectId: 'waraqati-ea6bc',
});
// الدخول يحفظه التطبيق بنفسه بعد التأكد أن الحساب للمالك.
const auth = initializeAuth(app, {
  persistence: inMemoryPersistence,
  popupRedirectResolver: browserPopupRedirectResolver,
});
auth.languageCode = 'ar';

window.waraqatiOwnerLogin = async (email) => {
  const provider = new GoogleAuthProvider();
  // بلا إيميل: يختار المدرس من حساباته المفتوحة.
  provider.setCustomParameters(
    email ? { login_hint: email } : { prompt: 'select_account' },
  );
  try {
    const { user } = await signInWithPopup(auth, provider);
    return JSON.stringify({
      idToken: await user.getIdToken(),
      refreshToken: user.refreshToken,
    });
  } catch (error) {
    return JSON.stringify({ error: error.code || String(error) });
  }
};
