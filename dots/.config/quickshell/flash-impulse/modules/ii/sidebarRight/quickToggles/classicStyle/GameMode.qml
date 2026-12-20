import qs.modules.common.widgets
import qs.services as Services

QuickToggleButton {
    buttonIcon: "gamepad"
    toggled: Services.GameMode.active
    onClicked: Services.GameMode.requestManual(!Services.GameMode.active)
    StyledToolTip { text: Services.GameMode.hint }
}
