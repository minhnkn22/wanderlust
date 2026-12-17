// Compare the same full-screen sky gradient and specular lobe. Each sample
// includes command submission and completion. No game FPS inference.
async function probe(api){
 const c=document.createElement('canvas')
 c.width=512;c.height=288
 let draw,release=()=>{}
 if(api==='WebGL 2'){
  const gl=c.getContext('webgl2',{antialias:false})
  if(!gl)return 'unavailable'
  const program=gl.createProgram()
  function part(kind,s){
   const shader=gl.createShader(kind)
   gl.shaderSource(shader,'#version 300 es\n'+s)
   gl.compileShader(shader)
   if(!gl.getShaderParameter(shader,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(shader))
   gl.attachShader(program,shader)
  }
  part(gl.VERTEX_SHADER,'void main(){gl_Position=vec4(float((gl_VertexID<<1)&2)*2.-1.,float(gl_VertexID&2)*2.-1.,0.,1.);}')
  part(gl.FRAGMENT_SHADER,'precision highp float;out vec4 c;void main(){vec2 uv=gl_FragCoord.xy/vec2(512.,288.);float l=pow(max(0.,1.-length(uv-vec2(.3,.6))),12.);c=vec4(mix(vec3(.95,.71,.43),vec3(.05,.16,.38),uv.y)+vec3(l),1.);}')
  gl.linkProgram(program)
  if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
  gl.useProgram(program)
  const buffer=new Uint8Array(4)
  draw=async()=>{gl.drawArrays(gl.TRIANGLES,0,3);gl.readPixels(0,0,1,1,gl.RGBA,gl.UNSIGNED_BYTE,buffer)}
  release=()=>gl.getExtension('WEBGL_lose_context')?.loseContext()
 }else{
  const adapter=await navigator.gpu?.requestAdapter()
  if(!adapter)return 'unavailable'
  const d=await adapter.requestDevice()
  const ctx=c.getContext('webgpu'),format=navigator.gpu.getPreferredCanvasFormat()
  ctx.configure({device:d,format})
  const module=d.createShaderModule({code:`
  @vertex fn vs(@builtin(vertex_index) i:u32)->@builtin(position) vec4f {
    return vec4f(f32((i<<1u)&2u)*2.-1.,f32(i&2u)*2.-1.,0.,1.);
  }
  @fragment fn fs(@builtin(position) p:vec4f)->@location(0) vec4f{
   let uv=vec2f(p.x/512.,1.-p.y/288.);
   let l=pow(max(0.,1.-length(uv-vec2f(.3,.6))),12.);
   return vec4f(mix(vec3f(.95,.71,.43),vec3f(.05,.16,.38),uv.y)+vec3f(l),1.);
  }`})
  const pipe=await d.createRenderPipelineAsync({layout:'auto',vertex:{module,entryPoint:'vs'},fragment:{module,entryPoint:'fs',targets:[{format}]}})
  draw=async()=>{
   const enc=d.createCommandEncoder()
   const pass=enc.beginRenderPass({colorAttachments:[{view:ctx.getCurrentTexture().createView(),loadOp:'clear',storeOp:'store'}]})
   pass.setPipeline(pipe);pass.draw(3);pass.end()
   d.queue.submit([enc.finish()]);await d.queue.onSubmittedWorkDone()
  }
  release=()=>{ctx.unconfigure();d.destroy()}
 }
 const times=[]
 try{
  for(let i=-3;i<12;i++){
   const start=performance.now();await draw();if(i>=0)times.push(performance.now()-start)
  }
  times.sort((a,b)=>a-b)
  return ((times[5]+times[6])*.5).toFixed(2)+' ms'
 }finally{release()}
}
