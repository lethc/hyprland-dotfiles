pragma ComponentBehavior: Bound
import QtQuick

// Native Wayland move/resize must start from the owning surface's mouse event.
Item {
    id: handles
    required property var window
    Repeater {
        model: [
            {edge:Qt.LeftEdge,cursor:Qt.SizeHorCursor,x:0,y:10,w:6,h:handles.height-20},
            {edge:Qt.RightEdge,cursor:Qt.SizeHorCursor,x:handles.width-6,y:10,w:6,h:handles.height-20},
            {edge:Qt.TopEdge,cursor:Qt.SizeVerCursor,x:10,y:0,w:handles.width-20,h:6},
            {edge:Qt.BottomEdge,cursor:Qt.SizeVerCursor,x:10,y:handles.height-6,w:handles.width-20,h:6},
            {edge:Qt.TopEdge|Qt.LeftEdge,cursor:Qt.SizeFDiagCursor,x:0,y:0,w:10,h:10},
            {edge:Qt.TopEdge|Qt.RightEdge,cursor:Qt.SizeBDiagCursor,x:handles.width-10,y:0,w:10,h:10},
            {edge:Qt.BottomEdge|Qt.LeftEdge,cursor:Qt.SizeBDiagCursor,x:0,y:handles.height-10,w:10,h:10},
            {edge:Qt.BottomEdge|Qt.RightEdge,cursor:Qt.SizeFDiagCursor,x:handles.width-10,y:handles.height-10,w:10,h:10}
        ]
        MouseArea {
            required property var modelData
            objectName:"resize-edge-"+modelData.edge
            x:modelData.x;y:modelData.y;width:Math.max(0,modelData.w);height:Math.max(0,modelData.h)
            cursorShape:modelData.cursor
            acceptedButtons:Qt.LeftButton
            preventStealing:true
            onPressed:handles.window.startSystemResize(modelData.edge)
        }
    }
}
