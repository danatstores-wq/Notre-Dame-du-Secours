import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  ActivityIndicator, Alert, BackHandler, Linking, PermissionsAndroid, Platform, Pressable, Share,
  StatusBar, StyleSheet, Text, View,
} from 'react-native';
import { WebView } from 'react-native-webview';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import * as FileSystem from 'expo-file-system/legacy';
import * as Sharing from 'expo-sharing';
import * as MediaLibrary from 'expo-media-library/legacy';
import * as Notifications from 'expo-notifications';

Notifications.setNotificationHandler({
  handleNotification: async () => ({
    shouldShowBanner: true,
    shouldShowList: true,
    shouldPlaySound: true,
    shouldSetBadge: false,
  }),
});

const WEBSITE_URL = 'https://danatstores-wq.github.io/Notre-Dame-du-Secours/';
const ANDROID_BUNDLED_SITE = 'file:///android_asset/site/index.html';
const BACKGROUND = '#101a31';
const GOLD = '#c8a96a';

function isTrustedParishUrl(value) {
  try {
    const url = new URL(value);
    if (Platform.OS === 'android' && url.protocol === 'file:') {
      return url.pathname.startsWith('/android_asset/site/');
    }
    return url.protocol === 'https:'
      && url.hostname === 'danatstores-wq.github.io'
      && url.pathname.startsWith('/Notre-Dame-du-Secours/');
  } catch {
    return false;
  }
}

export default function App() {
  const webViewRef = useRef(null);
  const [canGoBack, setCanGoBack] = useState(false);
  const [isLoading, setIsLoading] = useState(true);
  const [hasError, setHasError] = useState(false);
  const [mediaDownloadProgress, setMediaDownloadProgress] = useState(null);

  const downloadMediaWithProgress = async (url, fileUri, label) => {
    setMediaDownloadProgress({ label, percent: 0 });
    const task = FileSystem.createDownloadResumable(url, fileUri, {}, (progress) => {
      const total = progress.totalBytesExpectedToWrite || 0;
      const written = progress.totalBytesWritten || 0;
      const percent = total > 0 ? Math.min(100, Math.round((written / total) * 100)) : null;
      setMediaDownloadProgress({ label, percent });
    });
    try {
      return await task.downloadAsync();
    } finally {
      setMediaDownloadProgress(null);
    }
  };

  const goBack = useCallback(() => {
    if (canGoBack && webViewRef.current) {
      webViewRef.current.goBack();
      return true;
    }
    return false;
  }, [canGoBack]);

  useEffect(() => {
    const subscription = BackHandler.addEventListener('hardwareBackPress', goBack);
    return () => subscription.remove();
  }, [goBack]);

  const pendingNotificationRoute = useRef(null);
  const webViewReady = useRef(false);
  const routeFromNotification = useCallback((response) => {
    const data = response?.notification?.request?.content?.data || {};
    const section = data.section || (data.type === 'prayer_reply' ? 'prayerRequests' : '');
    if (!section) return;
    const route = { section, massDate: data.massDate || data.date || null, massId: data.massId || null };
    pendingNotificationRoute.current = route;
    if (webViewRef.current && webViewReady.current) {
      const payload = JSON.stringify(route);
      webViewRef.current.injectJavaScript(
        "window.dispatchEvent(new CustomEvent('parish-notification-open',{detail:" + payload + "})); true;",
      );
      pendingNotificationRoute.current = null;
    }
    const url = data.voiceNoteUrl;
    if (typeof url === 'string') {
      try {
        const parsed = new URL(url);
        if (parsed.protocol === 'https:' && parsed.hostname === 'notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev') {
          Linking.openURL(url).catch((error) => console.warn('Could not open announcement voice note:', error?.message || error));
        }
      } catch (error) {
        console.warn('Invalid announcement voice-note link:', error?.message || error);
      }
    }
  }, []);

  useEffect(() => {
    const subscription = Notifications.addNotificationResponseReceivedListener(routeFromNotification);
    Notifications.getLastNotificationResponseAsync().then((response) => {
      if (response) {
        routeFromNotification(response);
        Notifications.clearLastNotificationResponseAsync().catch(() => {});
      }
    }).catch(() => {});
    return () => subscription.remove();
  }, [routeFromNotification]);

  const handleNavigation = useCallback((request) => {
    const url = request.url || '';
    if (request.isTopFrame === false) return false;
    if (isTrustedParishUrl(url)) return true;
    if (url.startsWith('mailto:') || url.startsWith('tel:')) {
      Linking.openURL(url).catch(() => {});
    }
    return false;
  }, []);

  const handleParishVideo = async (url, action) => {
    try {
      const parsed = new URL(url);
      if (parsed.protocol !== 'https:' || parsed.hostname !== 'notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev') {
        throw new Error('Invalid parish video URL');
      }
      if (action === 'share' && !(await Sharing.isAvailableAsync())) {
        throw new Error('File sharing is not available on this device');
      }

      const requestedExt = parsed.pathname.match(/\.(mp4|mov|webm|m4v)$/i)?.[1]?.toLowerCase();
      const fileUri = `${FileSystem.cacheDirectory}parish-video-${Date.now()}.${requestedExt || 'mp4'}`;
      const download = await downloadMediaWithProgress(url, fileUri, 'Downloading parish video…');
      if (!download?.uri || download.status < 200 || download.status >= 300) {
        throw new Error(`The video download failed (HTTP ${download?.status || 'no response'})`);
      }
      const fileInfo = await FileSystem.getInfoAsync(download.uri);
      if (!fileInfo.exists || !fileInfo.size) {
        throw new Error('The parish server returned an empty video file');
      }

      const contentType = download.headers?.['Content-Type'] || download.headers?.['content-type'] || '';
      const ext = requestedExt || (contentType.includes('webm') ? 'webm' : contentType.includes('quicktime') ? 'mov' : 'mp4');
      const mimeType = ext === 'mov' ? 'video/quicktime' : ext === 'webm' ? 'video/webm' : 'video/mp4';

      if (action === 'share') {
        await Sharing.shareAsync(download.uri, {
          mimeType,
          dialogTitle: 'Share parish video',
          UTI: 'public.movie',
        });
        return;
      }

      // Android 12 and older need the legacy write-only storage grant. Android 13+ saves
      // directly through MediaStore and must not request broad photo/video read access.
      if (Platform.OS === 'android' && Platform.Version < 33) {
        const permission = await MediaLibrary.requestPermissionsAsync(true, []);
        if (!permission.granted) throw new Error('Allow storage access to save parish videos');
      }
      await MediaLibrary.saveToLibraryAsync(download.uri);
      Alert.alert('Saved', 'The parish video was saved to your device gallery.');
    } catch (error) {
      console.warn('Parish video action failed:', error?.message || error);
      Alert.alert(
        action === 'share' ? 'Video not shared' : 'Video not saved',
        error?.message || (action === 'share' ? 'Could not share this parish video.' : 'Could not save this parish video.'),
      );
    }
  };

  const saveParishPhoto = async (url) => {
    try {
      const parsed = new URL(url);
      if (parsed.protocol !== 'https:' || parsed.hostname !== 'notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev') throw new Error('Invalid photo URL');
      const ext = (parsed.pathname.match(/\.(jpg|jpeg|png|webp|gif)$/i)?.[1] || 'jpg').toLowerCase();
      const fileUri = `${FileSystem.cacheDirectory}parish-photo-${Date.now()}.${ext}`;
      const download = await downloadMediaWithProgress(url, fileUri, 'Downloading parish photo…');
      if (!download?.uri || download.status < 200 || download.status >= 300) {
        throw new Error('The photo could not be downloaded from the parish server');
      }
      // The app saves only this user-requested download; it does not browse the user's gallery.
      // Request write-only storage access only on Android 12 and older.
      if (Platform.OS === 'android' && Platform.Version < 33) {
        const permission = await MediaLibrary.requestPermissionsAsync(true, []);
        if (!permission.granted) throw new Error('Allow storage access to save parish photos');
      }
      await MediaLibrary.saveToLibraryAsync(download.uri);
      Alert.alert('Saved', 'The parish photo was saved to your device gallery.');
    } catch (error) {
      console.warn('Parish photo download failed:', error?.message || error);
      Alert.alert('Photo not saved', error?.message || 'Could not save this parish photo.');
    }
  };

  const shareParishPhoto = async (url) => {
    try {
      const parsed = new URL(url);
      if (parsed.protocol !== 'https:' || parsed.hostname !== 'notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev') throw new Error('Invalid photo URL');
      if (!(await Sharing.isAvailableAsync())) throw new Error('File sharing is not available on this device');
      const ext = (parsed.pathname.match(/\.(jpg|jpeg|png|webp|gif)$/i)?.[1] || 'jpg').toLowerCase();
      const fileUri = `${FileSystem.cacheDirectory}parish-photo-share-${Date.now()}.${ext}`;
      const download = await downloadMediaWithProgress(url, fileUri, 'Preparing parish photo to share…');
      if (!download?.uri || download.status < 200 || download.status >= 300) {
        throw new Error('The photo could not be downloaded from the parish server');
      }
      await Sharing.shareAsync(download.uri, {
        mimeType: ext === 'png' ? 'image/png' : ext === 'webp' ? 'image/webp' : ext === 'gif' ? 'image/gif' : 'image/jpeg',
        dialogTitle: 'Share parish photo',
        UTI: ext === 'png' ? 'public.png' : 'public.image',
      });
    } catch (error) {
      console.warn('Parish photo sharing failed:', error?.message || error);
      Alert.alert('Photo not shared', error?.message || 'Could not share this parish photo.');
    }
  };

  const retry = () => {
    setHasError(false);
    setIsLoading(true);
    webViewRef.current?.reload();
  };

  const source = Platform.OS === 'android'
    ? { uri: ANDROID_BUNDLED_SITE }
    : { uri: WEBSITE_URL };

  return (
    <SafeAreaProvider>
      <SafeAreaView style={styles.safeArea} edges={['top', 'bottom']}>
      <StatusBar barStyle="light-content" backgroundColor={BACKGROUND} />
      <View style={styles.container}>
        <WebView
          ref={webViewRef}
          source={source}
          style={styles.webView}
          originWhitelist={['https://danatstores-wq.github.io/*', 'file://*']}
          javaScriptEnabled
          mediaPlaybackRequiresUserAction={false}
          allowsInlineMediaPlayback
          mediaCapturePermissionGrantType="grantIfSameHostElsePrompt"
          domStorageEnabled
          sharedCookiesEnabled
          thirdPartyCookiesEnabled
          allowsBackForwardNavigationGestures
          setSupportMultipleWindows={false}
          allowFileAccess={Platform.OS === 'android'}
          allowFileAccessFromFileURLs={Platform.OS === 'android'}
          // Android serves the trusted bundled parish site from file://. Permit its
          // CSP-restricted HTTPS API calls (including the authenticated R2 upload).
          // The R2 Worker independently verifies the priest's Firebase ID token.
          allowUniversalAccessFromFileURLs={Platform.OS === 'android'}
          mixedContentMode="never"
          cacheEnabled
          onShouldStartLoadWithRequest={handleNavigation}
          onMessage={async (event) => {
            try {
              // Android's bundled file:// WebView does not reliably provide the sender URL
              // on postMessage events. Its top-level navigation is already restricted to the
              // bundled parish site by handleNavigation, so validate readiness there instead.
              // iOS loads the hosted site and continues to require an explicit trusted-origin check.
              const messageSource = event.nativeEvent?.url || '';
              if (!webViewReady.current || (Platform.OS !== 'android' && !isTrustedParishUrl(messageSource))) {
                console.warn('Ignored WebView message before the trusted parish page was ready.');
                return;
              }
              const message = JSON.parse(event.nativeEvent.data || '{}');
              if (message.type === 'OPEN_EXTERNAL_URL' && typeof message.url === 'string') {
                try {
                  const external = new URL(message.url);
                  if (external.protocol === 'https:' && !external.username && !external.password) {
                    await Linking.openURL(external.href);
                  }
                } catch (error) {
                  console.warn('Rejected invalid external parish link:', error?.message || error);
                }
              } else 
              if (message.type === 'SYNC_NOTIFICATION_BADGE' && typeof message.count === 'number' && Number.isFinite(message.count)) {
                const badgeCount = Math.max(0, Math.min(999, Math.trunc(Number(message.count))));
                Notifications.setBadgeCountAsync(badgeCount).catch((error) => console.warn('Could not sync notification badge:', error?.message || error));
              } else if (message.type === 'SAVE_PARISH_PHOTO' && typeof message.url === 'string') {
                saveParishPhoto(message.url);
              } else if (message.type === 'SHARE_PARISH_PHOTO' && typeof message.url === 'string') {
                shareParishPhoto(message.url);
              } else if ((message.type === 'DOWNLOAD_PARISH_VIDEO' || message.type === 'SHARE_PARISH_VIDEO') && typeof message.url === 'string') {
                handleParishVideo(message.url, message.type === 'DOWNLOAD_PARISH_VIDEO' ? 'download' : 'share');
              } else if (message.type === 'ENABLE_PRAYER_NOTIFICATIONS' && typeof message.requestId === 'string') {
                try {
                  if (Platform.OS === 'android') {
                    await Notifications.setNotificationChannelAsync('prayer-replies-sound-v2', {
                      name: 'Prayer request replies',
                      importance: Notifications.AndroidImportance.HIGH,
                      sound: 'default',
                      enableVibrate: true,
                      vibrationPattern: [0, 250, 250, 250],
                    });
                    await Notifications.setNotificationChannelAsync('parish-updates-sound-v2', {
                      name: 'Parish announcements and updates',
                      importance: Notifications.AndroidImportance.HIGH,
                      sound: 'default',
                      enableVibrate: true,
                      vibrationPattern: [0, 250, 250, 250],
                    });
                  }
                  let permission = await Notifications.getPermissionsAsync();
                  if (!permission.granted && permission.canAskAgain) {
                    permission = await Notifications.requestPermissionsAsync();
                  }
                  if (!permission.granted) {
                    const detail = JSON.stringify({ requestId: message.requestId, granted: false });
                    webViewRef.current?.injectJavaScript(
                      "window.dispatchEvent(new CustomEvent('native-push-token',{detail:" + detail + "})); true;",
                    );
                  } else {
                    const nativeToken = await Notifications.getDevicePushTokenAsync();
                    const detail = JSON.stringify({
                      requestId: message.requestId,
                      granted: true,
                      token: nativeToken.data,
                      platform: Platform.OS,
                    });
                    webViewRef.current?.injectJavaScript(
                      "window.dispatchEvent(new CustomEvent('native-push-token',{detail:" + detail + "})); true;",
                    );
                  }
                } catch (pushError) {
                  const detail = JSON.stringify({ requestId: message.requestId, granted: false, error: pushError?.message || 'Push registration failed.' });
                  webViewRef.current?.injectJavaScript(
                    "window.dispatchEvent(new CustomEvent('native-push-token',{detail:" + detail + "})); true;",
                  );
                }
              } else if (message.type === 'SCHEDULE_PARISH_REMINDER' && typeof message.requestId === 'string') {
                try {
                  const reminder = message.reminder || {};
                  if (!reminder.id || !reminder.fireAt || !reminder.title) throw new Error('Reminder details are incomplete.');
                  const fireAt = new Date(reminder.fireAt);
                  if (!Number.isFinite(fireAt.getTime()) || fireAt.getTime() <= Date.now()) throw new Error('The reminder time has already passed.');
                  let permission = await Notifications.getPermissionsAsync();
                  if (!permission.granted && permission.canAskAgain) permission = await Notifications.requestPermissionsAsync();
                  if (!permission.granted) throw new Error('Notification permission was not granted.');
                  if (Platform.OS === 'android') {
                    await Notifications.setNotificationChannelAsync('personal-reminders-v1', {
                      name: 'Personal parish reminders',
                      importance: Notifications.AndroidImportance.HIGH,
                      sound: 'default',
                      enableVibrate: true,
                      vibrationPattern: [0, 250, 250, 250],
                    });
                  }
                  const pending = await Notifications.getAllScheduledNotificationsAsync();
                  for (const notification of pending) {
                    if (notification.content?.data?.reminderEventId === reminder.eventId) {
                      await Notifications.cancelScheduledNotificationAsync(notification.identifier);
                    }
                  }
                  await Notifications.scheduleNotificationAsync({
                    content: {
                      title: reminder.title,
                      body: reminder.body || 'Your parish event is coming up.',
                      sound: 'default',
                      channelId: Platform.OS === 'android' ? 'personal-reminders-v1' : undefined,
                      data: {
                        type: 'personal_reminder',
                        reminderId: reminder.id,
                        reminderEventId: reminder.eventId,
                        section: reminder.section || 'massSchedule',
                        massDate: reminder.date || null,
                      },
                    },
                    trigger: { type: Notifications.SchedulableTriggerInputTypes.DATE, date: fireAt },
                  });
                  const detail = JSON.stringify({ requestId: message.requestId, success: true });
                  webViewRef.current?.injectJavaScript(
                    "window.dispatchEvent(new CustomEvent('native-parish-reminder-result',{detail:" + detail + "})); true;",
                  );
                } catch (reminderError) {
                  const detail = JSON.stringify({ requestId: message.requestId, success: false, error: reminderError?.message || 'Could not schedule reminder.' });
                  webViewRef.current?.injectJavaScript(
                    "window.dispatchEvent(new CustomEvent('native-parish-reminder-result',{detail:" + detail + "})); true;",
                  );
                }
              } else if (message.type === 'CANCEL_PARISH_REMINDER' && typeof message.requestId === 'string') {
                try {
                  const reminderId = message.reminder?.id;
                  if (reminderId) {
                    const pending = await Notifications.getAllScheduledNotificationsAsync();
                    for (const notification of pending) {
                      if (notification.content?.data?.reminderId === reminderId) {
                        await Notifications.cancelScheduledNotificationAsync(notification.identifier);
                      }
                    }
                  }
                  const detail = JSON.stringify({ requestId: message.requestId, success: true });
                  webViewRef.current?.injectJavaScript(
                    "window.dispatchEvent(new CustomEvent('native-parish-reminder-result',{detail:" + detail + "})); true;",
                  );
                } catch (reminderError) {
                  const detail = JSON.stringify({ requestId: message.requestId, success: false, error: reminderError?.message || 'Could not cancel reminder.' });
                  webViewRef.current?.injectJavaScript(
                    "window.dispatchEvent(new CustomEvent('native-parish-reminder-result',{detail:" + detail + "})); true;",
                  );
                }
              } else if (message.type === 'REQUEST_MICROPHONE_PERMISSION' && typeof message.requestId === 'string') {
                let granted = Platform.OS !== 'android';
                if (Platform.OS === 'android') {
                  const result = await PermissionsAndroid.request(
                    PermissionsAndroid.PERMISSIONS.RECORD_AUDIO,
                    {
                      title: 'Microphone permission',
                      message: 'Allow the parish priest to record voice notes for announcements and parish life.',
                      buttonPositive: 'Allow',
                      buttonNegative: 'Cancel',
                    },
                  );
                  granted = result === PermissionsAndroid.RESULTS.GRANTED;
                }
                const detail = JSON.stringify({ requestId: message.requestId, granted });
                webViewRef.current?.injectJavaScript(
                  "window.dispatchEvent(new CustomEvent('native-mic-permission',{detail:" + detail + "})); true;",
                );
              }
            } catch (error) { console.warn('Invalid WebView message:', error?.message || error); }
          }}
          onNavigationStateChange={(state) => setCanGoBack(state.canGoBack)}
          onLoadStart={() => { webViewReady.current = false; setHasError(false); setIsLoading(true); }}
          onLoadEnd={() => {
            setIsLoading(false);
            webViewReady.current = true;
            if (pendingNotificationRoute.current) {
              const route = pendingNotificationRoute.current;
              pendingNotificationRoute.current = null;
              const payload = JSON.stringify(route);
              webViewRef.current?.injectJavaScript(
                "window.dispatchEvent(new CustomEvent('parish-notification-open',{detail:" + payload + "})); true;",
              );
            }
          }}
          onError={() => { setIsLoading(false); setHasError(true); }}
          onContentProcessDidTerminate={retry}
          pullToRefreshEnabled
          startInLoadingState={false}
          renderLoading={() => null}
        />
        {mediaDownloadProgress && (
          <View style={styles.downloadOverlay} accessibilityRole="progressbar">
            <View style={styles.downloadCard}>
              <ActivityIndicator size="large" color={GOLD} />
              <Text style={styles.downloadTitle}>{mediaDownloadProgress.label}</Text>
              <View style={styles.downloadTrack}>
                <View style={[styles.downloadFill, mediaDownloadProgress.percent != null && { width: mediaDownloadProgress.percent + '%' }]} />
              </View>
              <Text style={styles.downloadPercent}>{mediaDownloadProgress.percent == null ? 'Downloading…' : mediaDownloadProgress.percent + '%'}</Text>
            </View>
          </View>
        )}
        {isLoading && !hasError && (
          <View style={styles.loadingOverlay} pointerEvents="none">
            <ActivityIndicator size="large" color={GOLD} />
          </View>
        )}
        {hasError && (
          <View style={styles.errorOverlay}>
            <Text style={styles.errorTitle}>Unable to load the parish app</Text>
            <Text style={styles.errorMessage}>Please check your internet connection and try again.</Text>
            <Pressable accessibilityRole="button" onPress={retry} style={styles.retryButton}>
              <Text style={styles.retryText}>Try again</Text>
            </Pressable>
          </View>
        )}
      </View>
      </SafeAreaView>
    </SafeAreaProvider>
  );
}

const styles = StyleSheet.create({
  safeArea: { flex: 1, backgroundColor: BACKGROUND },
  container: { flex: 1, backgroundColor: BACKGROUND },
  webView: { flex: 1, backgroundColor: BACKGROUND },
  downloadOverlay: {
    ...StyleSheet.absoluteFillObject, alignItems: 'center', justifyContent: 'center',
    backgroundColor: 'rgba(8, 13, 25, 0.72)', zIndex: 10,
  },
  downloadCard: {
    width: '82%', maxWidth: 340, padding: 24, borderRadius: 16,
    backgroundColor: '#17243e', alignItems: 'center',
  },
  downloadTitle: { color: '#ffffff', fontSize: 16, fontWeight: '600', textAlign: 'center', marginTop: 14, marginBottom: 18 },
  downloadTrack: { width: '100%', height: 8, borderRadius: 4, backgroundColor: '#34445f', overflow: 'hidden' },
  downloadFill: { height: 8, borderRadius: 4, backgroundColor: GOLD, width: '4%' },
  downloadPercent: { color: '#d6d9e0', fontSize: 14, marginTop: 10 },
  loadingOverlay: {
    ...StyleSheet.absoluteFillObject, alignItems: 'center',
    justifyContent: 'center', backgroundColor: BACKGROUND,
  },
  errorOverlay: {
    ...StyleSheet.absoluteFillObject, alignItems: 'center',
    justifyContent: 'center', paddingHorizontal: 28, backgroundColor: BACKGROUND,
  },
  errorTitle: {
    color: '#ffffff', fontSize: 19, fontWeight: '600',
    textAlign: 'center', marginBottom: 10,
  },
  errorMessage: {
    color: '#d6d9e0', fontSize: 15, lineHeight: 22,
    textAlign: 'center', marginBottom: 22,
  },
  retryButton: {
    minWidth: 132, alignItems: 'center', paddingHorizontal: 24,
    paddingVertical: 12, borderRadius: 8, backgroundColor: GOLD,
  },
  retryText: { color: '#101a31', fontSize: 15, fontWeight: '700' },
});
