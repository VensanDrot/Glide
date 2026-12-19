import SwiftUI

struct WindowGrid {
    let count: Int
    let columns: Int
    let scale: CGFloat
    let cell: CGSize
    let gap: CGFloat
    let viewport: CGSize
    var rows: Int { (count+columns-1)/columns }
    var pitch: CGFloat { cell.height+gap }
    var scrolls: Bool { CGFloat(rows)*pitch-gap > viewport.height+0.1 }

    init(count: Int, style: Int, size: Int, screen: CGSize) {
        self.count = count
        let width:CGFloat = [108,190,380][style]
        let height:CGFloat = [106,160,50][style]
        let space:CGFloat = style == 2 ? 4 : 8
        let available = CGSize(width:max(1,min(screen.width-52,screen.width*0.88)),
                               height:max(1,min(screen.height-64,screen.height*0.84)))
        var factor:CGFloat = [0.85,1,1.2][size]
        factor = min(factor,available.width/width)
        var cols = 1
        var lines = 1
        while true {
            let limit = style == 2 ? 1 : max(1,Int((available.width+space)/(width*factor+space)))
            lines = max(1,(count+limit-1)/limit)
            cols = max(1,(count+lines-1)/lines)
            if CGFloat(lines)*(height*factor+space)-space <= available.height || factor <= 0.75 || style == 2 { break }
            factor = max(0.75,factor-0.05)
        }
        columns = cols
        gap = space
        scale = factor
        cell = CGSize(width:width*factor,height:height*factor)
        viewport = CGSize(width:CGFloat(cols)*(width*factor+space)-space,
                          height:min(available.height,CGFloat(lines)*(height*factor+space)-space))
    }

    // Coordinates are relative to the complete grid, including scrolled rows.
    // Leave a small neutral band inside each edge to absorb pointer jitter.
    func hoverIndex(at point:CGPoint) -> Int? {
        guard count > 0, point.x >= 0, point.x < viewport.width,
              point.y >= 0, point.y < CGFloat(rows)*pitch-gap else { return nil }
        let row = Int(point.y/pitch)
        let n = min(columns,count-row*columns)
        let stride = cell.width+gap
        let x = point.x - CGFloat(columns-n)*stride/2
        guard x >= 0 else { return nil }
        let column = Int(x/stride)
        let dx = x-CGFloat(column)*stride, dy = point.y-CGFloat(row)*pitch
        guard column < n, dx >= 3, dx < cell.width-3, dy >= 3, dy < cell.height-3 else { return nil }
        return row*columns+column
    }

    func vertical(_ index:Int, _ direction:Int) -> Int {
        guard rows > 1 else { return index }
        let row = index/columns
        let target = (row+direction+rows)%rows
        let currentWidth = min(columns,count-row*columns)
        let nextWidth = min(columns,count-target*columns)
        let col = index%columns + (nextWidth-currentWidth)/2
        return target*columns + min(nextWidth-1,max(0,col))
    }

    func visible(at offset:CGFloat) -> Range<Int> {
        let start = max(0,min(rows-1,Int(floor(offset/pitch))))
        let end = min(rows,max(start+1,Int(ceil((offset+viewport.height)/pitch))))
        return start*columns..<min(count,end*columns)
    }
}

// A single layout keeps every item's identity stable while the highlight moves between rows.
struct CenteredRows: Layout {
    let columns:Int
    let gap:CGFloat
    func sizeThatFits(proposal:ProposedViewSize,subviews:Subviews,cache:inout ()) -> CGSize {
        guard let cell = subviews.first?.sizeThatFits(.unspecified) else { return .zero }
        let rows = (subviews.count+columns-1)/columns
        return CGSize(width:CGFloat(min(columns,subviews.count))*(cell.width+gap)-gap,
                      height:CGFloat(rows)*(cell.height+gap)-gap)
    }
    func placeSubviews(in bounds:CGRect,proposal:ProposedViewSize,subviews:Subviews,cache:inout ()) {
        guard let cell = subviews.first?.sizeThatFits(.unspecified) else { return }
        for (i,view) in subviews.enumerated() {
            let row = i/columns
            let n = min(columns,subviews.count-row*columns)
            let x = bounds.midX + (CGFloat(i%columns)-CGFloat(n-1)/2)*(cell.width+gap)
            let y = bounds.minY+CGFloat(row)*(cell.height+gap)
            view.place(at:CGPoint(x:x,y:y),anchor:.top,proposal:ProposedViewSize(cell))
        }
    }
}
