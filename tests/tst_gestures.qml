import QtQuick
import QtTest
import "../dots/.config/quickshell/flash-impulse/modules/common/widgets"
import "../dots/.config/quickshell/flash-impulse/modules/ii/screenTranslator"

Item {
    width: 500; height: 400
    ZoomViewport { id: view; anchors.fill: parent; Rectangle { anchors.fill: parent; color: "orange" } }
    WheelSteps { id: wheel }
    TestCase {
        name: "Gestures"
        when: windowShown

        function init() { view.reset(); wheel.remainder = 0 }
        function test_wheel() {
            compare(wheel.step(0,0,0,30,Qt.ScrollUpdate),0)
            compare(wheel.step(0,0,0,30,Qt.ScrollUpdate),-1)
            compare(wheel.step(0,120,0,10,Qt.NoScrollPhase),-1)
            compare(wheel.step(0,-120,0,-10,Qt.NoScrollPhase),1)
            compare(wheel.step(0,119,0,0,Qt.ScrollUpdate),0)
            compare(wheel.step(0,-10,0,0,Qt.ScrollUpdate),0)
            compare(wheel.remainder,-10)
            compare(wheel.step(0,-110,0,0,Qt.ScrollBegin),0)
            compare(wheel.step(0,0,80,20,Qt.ScrollUpdate),0)
            compare(wheel.remainder,0)
            compare(wheel.step(0,120,0,10,Qt.ScrollMomentum),0)
            compare(wheel.step(0,120,0,10,Qt.ScrollEnd),0)
            compare(wheel.step(0,0,0,0,Qt.ScrollEnd),0)
        }
        function test_zoom() {
            mouseWheel(view,130,150,0,120)
            tryVerify(()=>view.zoom>1)
            fuzzyCompare(view.offsetX+130*view.zoom,130,0.1)
            mouseWheel(view,130,150,0,-120)
            tryCompare(view,"changed",false)
        }
        function test_finger() {
            const t=touchEvent(view)
            t.press(0,view,90,80).commit()
            // Give the drag handler distinct frames for crossing the drag
            // threshold and translating. Qt may coalesce same-frame moves.
            for (const [x,y] of [[135,115], [165,140], [182,160]]) {
                wait(20)
                t.move(0,view,x,y).commit()
            }
            tryVerify(()=>view.offsetX>0 && view.offsetY>0)
            const x=view.offsetX
            t.release(0,view,182,160).commit()
            compare(view.offsetX,x)
            compare(view.zoom,1)
        }
        function test_pinch() {
            const t=touchEvent(view)
            t.press(0,view,150,200).press(1,view,350,200).commit()
            for(let i=1;i<=8;i++) {
                wait(20)
                t.move(0,view,150-10*i,200).move(1,view,350+10*i,200).commit()
            }
            tryVerify(()=>view.zoom>1.1)
            fuzzyCompare(view.offsetX+250*view.zoom,250,1)
            const z=view.zoom
            t.release(0,view,70,200).release(1,view,430,200).commit()
            fuzzyCompare(view.zoom,z,0.001)
        }
    }
}
