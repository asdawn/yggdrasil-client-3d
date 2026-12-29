// 行囊试排。at 为从零开始的左上格，穿在身上则只设置 worn。
const BagGrid = (() => {
  const W=8,H=5;
  function size(id,slot=0,kind=1) {
    if (id>=2100131 && id<=2100136) return [1,3];
    if (kind===5) return [1,2];
    if (kind!==1) return [1,1];
    const f=Math.floor(id/1000);
    if (slot===1) {
      if ([1021,1023,1074].includes(f)) return [2,4];
      if ([1002,1022].includes(f)) return [2,3];
      if ([1003,1005].includes(f)) return [1,2];
      if ([1001,1004,1006,1090].includes(f)) return [1,3];
    }
    if (slot===2) {
      if (f===1011) return [2,3];
      if (f===1012) return [1,3];
      if ([1013,1014].includes(f)) return [2,2];
      if (f===1015) return [1,2];
      if (f===1016) return [1,1];
    }
    if ([3,5,7].includes(slot)) return [2,2];
    if ([4,6].includes(slot)) return [2,3];
    if ([8,9,10].includes(slot)) return [1,1];
    if (slot===11) return f===1065?[3,2]:[2,3];
    throw Error("未配置装备 "+id);
  }
  function cells(row,at) {
    if (!Number.isInteger(at)||at<0||at%W+row.w>W||Math.floor(at/W)+row.h>H) return [];
    return Array.from({length:row.w*row.h},(_,i)=>at+i%row.w+Math.floor(i/row.w)*W);
  }
  function fits(rows,row,at) {
    const span=cells(row,at);
    return span.length>0 && rows.every(other=>other.worn||other===row||!cells(other,other.at).some(n=>span.includes(n)));
  }
  function first(rows,row) {
    for(let n=0;n<W*H;n++) if(fits(rows,row,n))return n;
    return -1;
  }
  const accepts=(row,slot)=>row.slot>0&&(row.slot===slot||(row.slot===8&&slot===9));
  function move(list,id,to) {
    const rows=list.map(r=>({...r})),row=rows.find(r=>r.id===id);
    if(!row)return null;
    if(to.worn) {
      if(!accepts(row,to.worn))return null;
      const old=rows.find(r=>r.worn===to.worn);
      if(old===row)return rows;
      const prev=row.at,from=row.worn;
      row.worn=to.worn; row.at=-1;
      if(old) {
        if(from) { if(!accepts(old,from))return null; old.worn=from; }
        else {
          old.at=fits(rows,old,prev)?prev:first(rows,old);
          if(old.at<0)return null;
          old.worn=0;
        }
      }
    } else {
      const at=to.at===undefined?first(rows,row):to.at;
      if(!fits(rows,row,at))return null;
      row.at=at;row.worn=0;
    }
    return rows;
  }
  function tidy(rows) {
    function pack(compare) {
      const done=rows.filter(r=>r.worn);
      for(const r of rows.filter(r=>!r.worn).sort(compare)){
        const at=first(done,r);
        if(at<0)return null;
        done.push({...r,at});
      }
      return done;
    }
    return pack((a,b)=>b.w*b.h-a.w*a.h||b.h-a.h||a.id-b.id)
        || pack((a,b)=>b.h-a.h||b.w-a.w||a.id-b.id);
  }
  return {W,H,size,cells,fits,first,move,tidy,accepts};
})();
if(typeof module!=="undefined")module.exports=BagGrid;
