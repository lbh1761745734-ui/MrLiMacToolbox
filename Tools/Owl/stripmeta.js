// Discard only textual metadata. Copy the original pixel stream and color information verbatim.
const fs=require('fs');
for (const f of process.argv.slice(2)) {
 const b=fs.readFileSync(f);
 if (b.subarray(0,8).toString('hex')!=='89504e470d0a1a0a') throw Error(f);
 const chunks=[b.subarray(0,8)];
 let i=8, n=0, ended=false;
 while(i<b.length){
   if (ended || i+12>b.length) throw Error(f);
   const end = i+12+b.readUInt32BE(i), tag=b.toString('ascii',i+4,i+8);
   if (end>b.length) throw Error(f);
   if(!['tEXt','zTXt','iTXt'].includes(tag))chunks.push(b.subarray(i,end));
   if(tag==='IDAT')n++;
   if(tag==='IEND')ended=true;
   i=end;
 }
 if(!n || !ended) throw Error(f);
 const out=Buffer.concat(chunks);
 if(out.includes('/Users/'))throw Error(f);
 if(out.length!==b.length){ fs.writeFileSync(f+'.tmp',out);fs.renameSync(f+'.tmp',f); }
}
