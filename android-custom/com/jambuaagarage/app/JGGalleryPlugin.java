package com.jambuaagarage.app;

import android.content.ContentValues;
import android.net.Uri;
import android.os.Build;
import android.provider.MediaStore;
import android.util.Base64;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import java.io.OutputStream;

@CapacitorPlugin(name = "JGGallery")
public class JGGalleryPlugin extends Plugin {
  @PluginMethod
  public void saveImage(PluginCall call) {
    String base64 = call.getString("data");
    String fileName = call.getString("fileName", "Nota_JAMBUAA.png");
    if (base64 == null || base64.isEmpty()) { call.reject("Data PNG kosong."); return; }
    Uri uri = null;
    try {
      byte[] bytes = Base64.decode(base64, Base64.DEFAULT);
      String safeName = fileName.replaceAll("[^A-Za-z0-9._-]", "_");
      if (!safeName.toLowerCase().endsWith(".png")) safeName += ".png";
      ContentValues values = new ContentValues();
      values.put(MediaStore.Images.Media.DISPLAY_NAME, safeName);
      values.put(MediaStore.Images.Media.MIME_TYPE, "image/png");
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        values.put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/JAMBUAA GARAGE");
        values.put(MediaStore.Images.Media.IS_PENDING, 1);
      }
      uri = getContext().getContentResolver().insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values);
      if (uri == null) throw new Exception("Android tidak dapat membuat file di Galeri.");
      try (OutputStream out = getContext().getContentResolver().openOutputStream(uri)) {
        if (out == null) throw new Exception("Tidak dapat membuka file Galeri.");
        out.write(bytes); out.flush();
      }
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        ContentValues ready = new ContentValues(); ready.put(MediaStore.Images.Media.IS_PENDING, 0);
        getContext().getContentResolver().update(uri, ready, null, null);
      }
      JSObject result = new JSObject(); result.put("saved", true); result.put("uri", uri.toString()); result.put("fileName", safeName);
      call.resolve(result);
    } catch (Exception e) {
      if (uri != null) try { getContext().getContentResolver().delete(uri, null, null); } catch (Exception ignored) {}
      call.reject("Gagal menyimpan ke Galeri: " + e.getMessage(), e);
    }
  }
}
