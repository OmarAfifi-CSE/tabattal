# Privacy Policy for Tabattal (تبتّل)

**Effective Date: August 2026**

Welcome to **Tabattal** (the "App"). This Privacy Policy explains my practices regarding the collection, use, and disclosure of information when you use the App.

Tabattal was built as a passion project and a *Sadaqa Jariya* (continuous charity). My core principle is absolute privacy, zero tracking, and an uninterrupted, distraction-free Quranic experience.

---

### 1. Information Collection and Use

**I do not collect, store, or share any personal data.**

The App operates locally on your device. It does not require you to create an account, does not track your behavior, and does not harvest any personally identifiable information (PII) such as your name, email address, phone number, or precise location.

---

### 2. Photos, Videos, and Device Storage (Media Studio & Sharing)

Tabattal includes creative media tools, such as the **Quran Video Studio**, **Verse Card Designer**, and **Mushaf Page Exporter**. 

- **Selecting Background Media:** The App allows you to choose images or videos from your local device gallery to use as backgrounds for video creation. This access is facilitated through the standard Android Photo Picker.
- **Saving Rendered Media:** The App saves exported video reels, verse cards, and Mushaf page snapshots directly to your device's photo gallery / local storage.
- **On-Device Processing (Android & Windows):** On the Android and Windows apps, all video encoding and image rendering (powered by the integrated FFmpeg engine) take place **entirely on your local device**. Your media is never uploaded on these platforms.
- **Temporary Server-Side Processing (Web version only):** On the Web version, video export requires sending the render payload (the rendered frame/overlay images, recitation timing data, and — when you supply one — your custom background video) to a processing server that performs the FFmpeg encoding and returns the finished file. **The server does not store your media**: uploads and outputs exist only in temporary storage for the duration of the request and are deleted when processing completes. This is the only case in which your media leaves your device, and it applies exclusively to the Web version's video-export feature.

---

### 3. Network Access and Downloaded Content

The App requires network/internet access strictly for essential functional features requested by the user:
- **Quranic Audio Recitations:** To stream or download audio files for offline listening.
- **Tafsir & Translations:** To fetch Tafsir or translation databases when requested.
- **In-App Updates:** To check for critical app updates via Google Play services, Microsoft Store, or repository configuration.

None of your recitation listening habits, search queries, bookmarks, or download histories are transmitted to me or any third party.

---

### 4. Background Audio & Foreground Service

To provide continuous, uninterrupted audio recitation while multitasking or when your screen is locked, Tabattal uses the Android `FOREGROUND_SERVICE_MEDIA_PLAYBACK` service. This service is used exclusively for playing Quranic audio and providing standard lock-screen and notification playback controls.

---

### 5. Advertising and Analytics

Tabattal is **100% Ad-Free**. I do not use third-party advertising networks, nor do I integrate third-party analytics or tracking SDKs (such as Google Analytics, Firebase Analytics, or Facebook Pixel).

---

### 6. Children’s Privacy

Because the App does not collect any personal information and contains no advertisements or user-generated public communication channels, it is completely safe for children of all ages. Tabattal complies with the Children’s Online Privacy Protection Act (COPPA) and international child privacy standards.

---

### 7. Third-Party Content & Audio Recitations Disclaimer

- **Quranic Audio Content:** Tabattal does not claim ownership of any Quranic audio recitations available within the App. All recitation streams and audio downloads are retrieved from publicly accessible, open-access Quranic archives and APIs (such as EveryAyah and MP3Quran) strictly for religious, educational, and non-commercial benefit. All master recording and vocal performance rights belong entirely to their respective reciters, estates, and original recording producers.
- **Media Studio & Social Media Publishing:** Users utilizing the **Quran Video Studio**, **Verse Card Designer**, or any media export tools are solely responsible for how and where they publish, share, or monetize their rendered media. Certain recitations may be subject to third-party digital distribution agreements or automated platform policies (such as YouTube Content ID or Meta Rights Manager). Tabattal accepts no liability for claims, copyright strikes, or platform-level restrictions resulting from users publicly redistributing exported content on external platforms.

---

### 8. Changes to This Privacy Policy

I may update this Privacy Policy from time to time to reflect new features or regulatory requirements. Any updates will be published in the App's official repository. Your continued use of the App following any changes indicates your acceptance of the updated policy.

---

### 9. Contact Us

If you have any questions, suggestions, or concerns regarding this Privacy Policy or the App, please feel free to reach out:

- **Email:** tabattal@omar-afifi.com  
- **Website:** https://omar-afifi.com  
- **Developer:** Omar Afifi  
- **Project Repository:** https://github.com/OmarAfifi-CSE/tabattal
