var ul = document.querySelector('.menu');
var inc = document.getElementById('inc');
var n = document.getElementById('n');
var intro = document.getElementById('intro');
var remote = document.getElementById('remote');

fetch('/hello.txt').then(function(r){
	return r.text();
}).then(function(t){
	remote.textContent = 'remote: ' + t.trim();
});

inc.addEventListener('click', function(){
	var k = (Number(n.textContent) || 0) + 1;
	n.textContent = String(k);
	var li = document.createElement('li');
	li.textContent = 'item ' + k;
	ul.appendChild(li);
});

intro.addEventListener('clear', function(){
	var kids = ul.children;
	for (var i = kids.length - 1; i >= 0; i--)
		ul.removeChild(kids[i]);
});
