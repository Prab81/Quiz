import Toybox.Lang;
import Toybox.WatchUi;

//! Handles the system power-budget contract for partial updates. If the
//! sweeping-seconds partial-update redraw ever costs more than Garmin's
//! allotted per-second power budget, the system calls onPowerBudgetExceeded
//! and we must stop issuing partial updates (fall back to once-a-minute
//! full redraws) to protect battery life and pass Connect IQ store review.
class EpicPrestigeDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as EpicPrestigeView;

    function initialize(view as EpicPrestigeView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPowerBudgetExceeded(powerInfo as WatchUi.WatchFacePowerInfo) as Void {
        _view.turnOffPartialUpdates();
    }
}
