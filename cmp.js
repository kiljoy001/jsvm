var a = [1, 2, 3, 4];
var b = a.filter(function(x){ return x > 2; });
var c = a.map(function(x){ return x * 2; });
print(b.join(",") + " " + c.join(","));
var o = {x: 1, y: 2};
print(Object.keys(o).join(","));
print(3 > 2);
print("b" > "a");
print(1 == 1);
