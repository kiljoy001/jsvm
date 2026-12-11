var log = "";
setTimeout(function(){ log = log + "a"; }, 30);
setTimeout(function(){ log = log + "b"; }, 10);
setTimeout(function(){ print(log); }, 60);
