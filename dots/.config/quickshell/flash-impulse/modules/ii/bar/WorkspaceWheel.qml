import qs.modules.common.widgets
import Quickshell.Hyprland

WheelSteps {
    onStepped: direction => Hyprland.dispatch(direction > 0
        ? 'hl.dsp.focus({workspace = "r+1"})'
        : 'hl.dsp.focus({workspace = "r-1"})')
}
