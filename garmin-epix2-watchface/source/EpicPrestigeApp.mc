import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class EpicPrestigeApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() as Array<Views or InputDelegates>? {
        var view = new EpicPrestigeView();
        var delegate = new EpicPrestigeDelegate(view);
        return [view, delegate];
    }

    //! Fired whenever the user changes a setting in Garmin Connect / on-device
    //! menu. The dial theme is baked into an offscreen bitmap for efficiency,
    //! so flag it dirty here rather than rebuilding on every frame.
    function onSettingsChanged() as Void {
        EpicPrestigeView.themeDirty = true;
        WatchUi.requestUpdate();
    }
}

function getApp() as EpicPrestigeApp {
    return Application.getApp() as EpicPrestigeApp;
}
