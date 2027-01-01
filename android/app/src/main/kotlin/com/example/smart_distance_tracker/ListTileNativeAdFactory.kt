
package com.example.smart_distance_tracker

import android.content.Context
import android.view.LayoutInflater
import android.view.View
import android.widget.ImageView
import android.widget.TextView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.plugins.googlemobileads.NativeAdFactory

class ListTileNativeAdFactory(
    private val context: Context
) : NativeAdFactory {

    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: MutableMap<String, Any>?
    ): NativeAdView {

        val adView = LayoutInflater.from(context)
            .inflate(R.layout.list_tile_native_ad, null) as NativeAdView

        val smallAdLabel =
            adView.findViewById<TextView>(
                R.id.tv_list_tile_native_ad_attribution_small
            )

        val largeAdLabel =
            adView.findViewById<TextView>(
                R.id.tv_list_tile_native_ad_attribution_large
            )

        val iconView =
            adView.findViewById<ImageView>(
                R.id.iv_list_tile_native_ad_icon
            )

        val headlineView =
            adView.findViewById<TextView>(
                R.id.tv_list_tile_native_ad_headline
            )

        val bodyView =
            adView.findViewById<TextView>(
                R.id.tv_list_tile_native_ad_body
            )

        val icon = nativeAd.icon

        if (icon != null) {
            smallAdLabel.visibility = View.VISIBLE
            largeAdLabel.visibility = View.INVISIBLE
            iconView.setImageDrawable(icon.drawable)
        } else {
            smallAdLabel.visibility = View.INVISIBLE
            largeAdLabel.visibility = View.VISIBLE
        }

        adView.iconView = iconView

        headlineView.text = nativeAd.headline
        adView.headlineView = headlineView

        bodyView.text = nativeAd.body
        bodyView.visibility =
            if (nativeAd.body != null) View.VISIBLE else View.INVISIBLE

        adView.bodyView = bodyView

        adView.setNativeAd(nativeAd)

        return adView
    }
}
