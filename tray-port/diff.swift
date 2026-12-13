import AppKit
func load(_ p:String)->CGImage{ let s=CGImageSourceCreateWithURL(URL(fileURLWithPath:p) as CFURL,nil)!; return CGImageSourceCreateImageAtIndex(s,0,nil)! }
func px(_ im:CGImage,_ r:CGRect)->[UInt8]{ let c=im.cropping(to:r)!; let w=c.width,h=c.height; var d=[UInt8](repeating:0,count:w*h*4)
 let ctx=CGContext(data:&d,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
 ctx.draw(c,in:CGRect(x:0,y:0,width:w,height:h)); return d }
let a=load(CommandLine.arguments[1]), b=load(CommandLine.arguments[2])
let W=1600,H=686
let ra=px(a,CGRect(x:200,y:66,width:W,height:H)), rb=px(b,CGRect(x:200,y:0,width:W,height:H))
var bad=0,mx=0,x0=W,y0=H,x1=0,y1=0; var out=[UInt8](repeating:255,count:W*H*4)
for i in 0..<(W*H){ var m=0; for c in 0..<3 { m=max(m,abs(Int(ra[i*4+c])-Int(rb[i*4+c]))) }
 if m>2 { bad+=1; mx=max(mx,m); let x=i%W,y=i/W; x0=min(x0,x);y0=min(y0,y);x1=max(x1,x);y1=max(y1,y); out[i*4]=255;out[i*4+1]=0;out[i*4+2]=0 } else { let g=UInt8(Int(ra[i*4])/2+127); out[i*4]=g;out[i*4+1]=g;out[i*4+2]=g } }
print("pixels",W*H,"differing(>2)",bad,"maxdiff",mx,"bbox",x0,y0,x1,y1)
let ctx=CGContext(data:&out,width:W,height:H,bitsPerComponent:8,bytesPerRow:W*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
let rep=NSBitmapImageRep(cgImage:ctx.makeImage()!); try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"diff.png"))
