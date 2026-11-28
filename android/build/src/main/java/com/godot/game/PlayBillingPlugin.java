package com.godot.game;

import android.content.Intent;
import com.google.android.play.core.appupdate.AppUpdateManager;
import com.google.android.play.core.appupdate.AppUpdateManagerFactory;
import com.google.android.play.core.appupdate.AppUpdateOptions;
import com.google.android.play.core.install.model.AppUpdateType;
import com.google.android.play.core.install.model.UpdateAvailability;
import androidx.annotation.NonNull;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.ConsumeParams;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Collections;
import java.util.List;
import java.util.Set;

/** Google Play's non-consumable remove_ads product, exposed to GDScript. */
public class PlayBillingPlugin extends GodotPlugin {
    private static final String REMOVE_ADS = "remove_ads";
    private static final Set<String> CONSUMABLES = Set.of("cofee", "coins_1000", "coins_2000", "coins_3000");
    private static final SignalInfo CATALOG = new SignalInfo("catalog_price", String.class, String.class);
    private static final SignalInfo CONSUMABLE = new SignalInfo("consumable_purchased", String.class, String.class, Integer.class);
    private static final SignalInfo READY = new SignalInfo("billing_ready");
    private static final SignalInfo PRODUCT = new SignalInfo("product_info", String.class);
    private static final SignalInfo PURCHASED = new SignalInfo("purchase_completed");
    private static final SignalInfo PENDING = new SignalInfo("purchase_pending");
    private static final SignalInfo OWNERSHIP = new SignalInfo("ownership_checked", Boolean.class);
    private static final SignalInfo ERROR = new SignalInfo("purchase_failed", String.class);

    private static final SignalInfo UPDATE_AVAILABLE = new SignalInfo("app_update_available");
    private static final SignalInfo UPDATE_FALLBACK = new SignalInfo("app_update_fallback");
    private final GodotApp activity;
    private BillingClient client;

    public PlayBillingPlugin(Godot godot) {
        super(godot);
        this.activity = (GodotApp) godot.getActivity();
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "PlayBilling";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        return Set.of(READY, PRODUCT, PURCHASED, PENDING, OWNERSHIP, ERROR, CATALOG, CONSUMABLE, UPDATE_AVAILABLE, UPDATE_FALLBACK);
    }

    @UsedByGodot
    public void startConnection() {
        activity.runOnUiThread(() -> {
            if (client == null) {
                client = BillingClient.newBuilder(activity)
                        .setListener(this::onPurchasesUpdated)
                        .enablePendingPurchases(PendingPurchasesParams.newBuilder()
                                .enableOneTimeProducts().build())
                        .enableAutoServiceReconnection()
                        .build();
            }
            if (client.isReady()) {
                onConnected();
                return;
            }
            client.startConnection(new BillingClientStateListener() {
                @Override
                public void onBillingSetupFinished(@NonNull BillingResult result) {
                    if (result.getResponseCode() == BillingClient.BillingResponseCode.OK) {
                        onConnected();
                    } else {
                        emitError("Google Play billing is unavailable.");
                    }
                }

                @Override
                public void onBillingServiceDisconnected() {
                    // Automatic service reconnection handles the next request.
                }
            });
        });
    }

    private void onConnected() {
        emitOnMain(READY);
        queryPurchases();
        queryProduct(REMOVE_ADS, false);
        for (String id : CONSUMABLES) queryProduct(id, false);
    }

    @UsedByGodot
    public void queryPurchases() {
        if (client == null || !client.isReady()) return;
        QueryPurchasesParams params = QueryPurchasesParams.newBuilder()
                .setProductType(BillingClient.ProductType.INAPP).build();
        client.queryPurchasesAsync(params, (result, purchases) -> {
            if (result.getResponseCode() != BillingClient.BillingResponseCode.OK) return;
            boolean owned = false;
            for (Purchase purchase : purchases) {
                if (purchase.getProducts().contains(REMOVE_ADS)
                        && purchase.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
                    owned = true;
                }
                processPurchase(purchase);
            }
            emitOnMain(OWNERSHIP, owned);
        });
    }

    @UsedByGodot
    public void purchaseRemoveAds() {
        if (client == null || !client.isReady()) {
            emitError("Google Play billing is not ready.");
            return;
        }
        purchaseProduct(REMOVE_ADS);
    }

    @UsedByGodot
    public void purchaseProduct(String id) {
        if (!REMOVE_ADS.equals(id) && !CONSUMABLES.contains(id)) return;
        if (client == null || !client.isReady()) {
            emitError("Google Play billing is not ready.");
            return;
        }
        queryProduct(id, true);
    }

    @UsedByGodot
    public void consumeProduct(String token) {
        if (client == null || !client.isReady()) return;
        client.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build(),
                (result, ignored) -> {
                    if (result.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                        emitError("Google Play will retry finalizing the purchase.");
                    }
                });
    }

    private void queryProduct(String id, boolean launchPurchase) {
        QueryProductDetailsParams.Product product = QueryProductDetailsParams.Product.newBuilder()
                .setProductId(id)
                .setProductType(BillingClient.ProductType.INAPP)
                .build();
        QueryProductDetailsParams params = QueryProductDetailsParams.newBuilder()
                .setProductList(Collections.singletonList(product)).build();
        client.queryProductDetailsAsync(params, (result, detailsResult) -> {
            if (result.getResponseCode() != BillingClient.BillingResponseCode.OK
                    || detailsResult.getProductDetailsList().isEmpty()) {
                if (launchPurchase) emitError("This item is unavailable in Google Play.");
                return;
            }
            ProductDetails details = detailsResult.getProductDetailsList().get(0);
            List<ProductDetails.OneTimePurchaseOfferDetails> offers =
                    details.getOneTimePurchaseOfferDetailsList();
            if (offers == null || offers.isEmpty()) {
                if (launchPurchase) emitError("This item has no available purchase offer.");
                return;
            }
            ProductDetails.OneTimePurchaseOfferDetails offer = offers.get(0);
            if (REMOVE_ADS.equals(id)) emitOnMain(PRODUCT, offer.getFormattedPrice());
            else emitOnMain(CATALOG, id, offer.getFormattedPrice());
            if (!launchPurchase) return;

            BillingFlowParams.ProductDetailsParams.Builder item =
                    BillingFlowParams.ProductDetailsParams.newBuilder()
                            .setProductDetails(details)
                            .setOfferToken(offer.getOfferToken());
            BillingFlowParams flow = BillingFlowParams.newBuilder()
                    .setProductDetailsParamsList(Collections.singletonList(item.build()))
                    .build();
            activity.runOnUiThread(() -> {
                BillingResult launchResult = client.launchBillingFlow(activity, flow);
                if (launchResult.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                    emitError("Google Play could not start the purchase.");
                }
            });
        });
    }

    private void onPurchasesUpdated(BillingResult result, List<Purchase> purchases) {
        if (result.getResponseCode() == BillingClient.BillingResponseCode.USER_CANCELED) return;
        if (result.getResponseCode() != BillingClient.BillingResponseCode.OK || purchases == null) {
            emitError("Purchase did not complete.");
            return;
        }
        for (Purchase purchase : purchases) processPurchase(purchase);
    }

    private void processPurchase(Purchase purchase) {
        if (purchase.getPurchaseState() == Purchase.PurchaseState.PENDING) {
            emitOnMain(PENDING);
            return;
        }
        if (purchase.getPurchaseState() != Purchase.PurchaseState.PURCHASED) return;
        if (!purchase.getProducts().contains(REMOVE_ADS)) {
            for (String id : purchase.getProducts()) {
                if (CONSUMABLES.contains(id)) {
                    emitOnMain(CONSUMABLE, id, purchase.getPurchaseToken(), purchase.getQuantity());
                    return;
                }
            }
            return;
        }
        emitOnMain(PURCHASED);
        if (!purchase.isAcknowledged()) {
            AcknowledgePurchaseParams params = AcknowledgePurchaseParams.newBuilder()
                    .setPurchaseToken(purchase.getPurchaseToken()).build();
            client.acknowledgePurchase(params, result -> {
                if (result.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                    // Query again on the next launch so acknowledgment can be retried.
                    emitError("Purchase saved; Google Play acknowledgment will retry.");
                }
            });
        }
    }

    @UsedByGodot
    public void shareText(String text) {
        activity.runOnUiThread(() -> {
            Intent intent = new Intent(Intent.ACTION_SEND);
            intent.setType("text/plain");
            intent.putExtra(Intent.EXTRA_TEXT, text);
            activity.startActivity(Intent.createChooser(intent, null));
        });
    }

    @UsedByGodot
    public void checkForUpdate() {
        activity.runOnUiThread(() -> AppUpdateManagerFactory.create(activity).getAppUpdateInfo()
                .addOnSuccessListener(info -> {
                    if (info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE
                            || info.updateAvailability() == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS) {
                        emitOnMain(UPDATE_AVAILABLE);
                    }
                }));
    }

    @UsedByGodot
    public void startUpdate() {
        activity.runOnUiThread(() -> {
            AppUpdateManager manager = AppUpdateManagerFactory.create(activity);
            manager.getAppUpdateInfo().addOnSuccessListener(info -> {
                if (!info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE)) {
                    emitOnMain(UPDATE_FALLBACK);
                    return;
                }
                try {
                    boolean started = manager.startUpdateFlowForResult(info, activity,
                            AppUpdateOptions.newBuilder(AppUpdateType.IMMEDIATE).build(), 402);
                    if (!started) emitOnMain(UPDATE_FALLBACK);
                } catch (android.content.IntentSender.SendIntentException exception) {
                    emitOnMain(UPDATE_FALLBACK);
                }
            }).addOnFailureListener(error -> emitOnMain(UPDATE_FALLBACK));
        });
    }

    private void emitError(String message) {
        emitOnMain(ERROR, message);
    }

    private void emitOnMain(SignalInfo signal, Object... args) {
        runOnRenderThread(() -> emitSignal(signal.getName(), args));
    }
}
