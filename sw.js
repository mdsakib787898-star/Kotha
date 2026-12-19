self.addEventListener('install',function(){self.skipWaiting()});
self.addEventListener('activate',function(e){e.waitUntil(clients.claim())});
self.addEventListener('push',function(e){
  var d={};try{d=e.data.json()}catch(x){}
  e.waitUntil(clients.matchAll({type:'window',includeUncontrolled:true}).then(function(cl){
    if(cl.some(function(c){return c.visibilityState==='visible'}))return;
    var tag='call-'+d.callId;
    return self.registration.showNotification(d.name||'কথা',{
      body:d.kind==='audio'?'ইনকামিং ভয়েস কল':'ইনকামিং ভিডিও কল',
      icon:d.photo||'icon-192.png',badge:'icon-192.png',tag:tag,renotify:true,requireInteraction:true,
      vibrate:[400,200,400,200,400,200,400],data:d,timestamp:Date.now(),
      actions:[{action:'decline',title:'কাটুন'},{action:'answer',title:'ধরুন'}]
    }).then(function(){return new Promise(function(r){setTimeout(r,45000)})}).then(function(){
      return self.registration.getNotifications({tag:tag}).then(function(l){l.forEach(function(n){n.close()})});
    });
  }));
});
self.addEventListener('notificationclick',function(e){
  e.notification.close();
  if(e.action==='decline')return;
  e.waitUntil(clients.matchAll({type:'window',includeUncontrolled:true}).then(function(cl){
    for(var i=0;i<cl.length;i++){if('focus' in cl[i]){cl[i].postMessage({type:'check-call'});return cl[i].focus()}}
    return clients.openWindow('./index.html');
  }));
});
