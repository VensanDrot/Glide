import SwiftUI

// Local illustrations keep the Appearance pane private until explicitly requested.
struct SampleWindow: View {
    let name:String
    var body:some View {
        Canvas { c,size in
            c.scaleBy(x:size.width/170,y:size.height/110)
            func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color,_ r:CGFloat=0) {
                c.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
            }
            func label(_ str:String,_ x:CGFloat,_ y:CGFloat,_ pt:CGFloat,_ color:Color = .black) {
                c.draw(Text(str).font(.system(size:pt,weight:.semibold)).foregroundColor(color),at:CGPoint(x:x,y:y),anchor:.leading)
            }
            rect(0,0,170,110,.white)
            if name == "Maps" {
                rect(0,0,170,110,Color(red:0.94,green:0.91,blue:0.85))
                rect(27,34,44,31,.green.opacity(0.32),4)
                rect(113,69,40,26,.green.opacity(0.32),3)
                var river = Path()
                river.move(to:CGPoint(x:10,y:115))
                river.addCurve(to:CGPoint(x:145,y:6),control1:CGPoint(x:69,y:52),control2:CGPoint(x:106,y:92))
                c.stroke(river,with:.color(.cyan.opacity(0.52)),lineWidth:15)
                for i in -2...11 {
                    let x = CGFloat(i)*19
                    var road = Path()
                    road.move(to:CGPoint(x:x,y:14))
                    road.addLine(to:CGPoint(x:x-34,y:112))
                    road.move(to:CGPoint(x:0,y:x))
                    road.addLine(to:CGPoint(x:170,y:x+45))
                    c.stroke(road,with:.color(i == 2 ? .orange : .white),lineWidth:i == 2 ? 2.6 : 1.7)
                }
                label("London",65,46,9)
                rect(86,54,12,12,.white,6)
                rect(88,56,8,8,.red,4)
            } else {
                rect(0,0,51,110,Color(white:0.93))
                for i in 0..<5 {
                    let y = CGFloat(18+i*19)
                    if i == 1 { rect(3,y-2,45,17,name == "Notes" ? .yellow.opacity(0.65) : .blue.opacity(0.8),3) }
                    if name == "Messages" { rect(5,y+1,11,11,[Color.purple,.mint,.pink,.orange,.cyan][i],6) }
                    rect(19,y+3,19,2,.black.opacity(0.42),1)
                    rect(19,y+8,26,2,.black.opacity(0.19),1)
                }
                if name == "Messages" {
                    for i in 0..<5 {
                        let y = CGFloat(19+i*15)
                        let right = i%2 == 1
                        let width = CGFloat([48,63,54,41,66][i])
                        let x = right ? 163-width : 58
                        rect(x,y,width,12,right ? .blue : Color(white:0.91),6)
                        rect(x+6,y+5,width-12,2,right ? .white.opacity(0.8) : .gray.opacity(0.65),1)
                    }
                    rect(61,97,101,9,Color(white:0.92),5)
                } else {
                    label("Weekend plans",60,28,10)
                    for (i,t) in ["Pick up bikes","Meet at the park","Lunch by the river","Photo walk"].enumerated() {
                        let y = CGFloat(45+i*14)
                        rect(60,y-3,6,6,i<2 ? .orange : .gray.opacity(0.3),3)
                        label(t,71,y,6)
                    }
                }
            }
            rect(0,0,170,14,Color(white:0.96))
            for (i,color) in [Color.red,.orange,.green].enumerated() { rect(CGFloat(6+i*7),5,4,4,color,2) }
            label(name,75,7,6)
        }.accessibilityHidden(true)
    }
}
