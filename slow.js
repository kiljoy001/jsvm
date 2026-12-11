setTimeout(function(){ print("timer first"); }, 100);
fetch('/slow').then(function(r){ return r.text(); }).then(function(t){ print("fetch done: " + t.trim()); });
