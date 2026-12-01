import { Capacitor, registerPlugin } from '@capacitor/core';
const JGGallery = registerPlugin('JGGallery');
import { Share } from '@capacitor/share';
import { Filesystem, Directory } from '@capacitor/filesystem';
import { Printer } from '@capgo/capacitor-printer';

// Selalu pasang objek diagnostik lebih dahulu agar halaman dapat menjelaskan
// kegagalan bridge, bukan diam tanpa reaksi.
window.JGNative = {
  ready: true,
  isNative: false,
  Share: null,
  Filesystem: null,
  Directory: null,
  Printer: null,
  Gallery: JGGallery,
  bridgeError: null
};

try {
  window.JGNative.isNative = Capacitor.isNativePlatform();
  window.JGNative.Share = Share;
  window.JGNative.Filesystem = Filesystem;
  window.JGNative.Directory = Directory;
  window.JGNative.Printer = Printer;
  window.JGNative.platform = Capacitor.getPlatform();
} catch (error) {
  window.JGNative.ready = false;
  window.JGNative.bridgeError = String(error?.message || error);
  console.error('JGNative bridge initialization failed', error);
}
