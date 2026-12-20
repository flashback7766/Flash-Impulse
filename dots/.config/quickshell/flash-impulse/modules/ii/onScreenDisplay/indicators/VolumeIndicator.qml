import qs.services
import QtQuick
import qs.modules.ii.onScreenDisplay

OsdValueIndicator {
    id: osdValues
    value: Audio.sink?.audio?.volume ?? 0
    muted: Audio.sink?.audio?.muted ?? false
    icon: muted ? "volume_off" : value <= 0 ? "volume_mute" : value < 0.5 ? "volume_down" : "volume_up"
    name: muted ? Translation.tr("Sound muted") : Translation.tr("Volume")
}
