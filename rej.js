fetch('http://192.168.2.2:1/nope').then(function(r){ print("resolved"); }).catch(function(e){ print("caught: " + e); });
fetch('http://192.168.2.2:18999/hello.txt').then(function(r){ return r.text(); }).then(function(t){ print("ok: " + t.trim()); }).catch(function(e){ print("bad: " + e); });
