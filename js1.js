var n = document.getElementById('n');
var inc = document.getElementById('inc');
var app = document.getElementById('app');
var k = 0;

inc.addEventListener('click', function(){
	k = k + 1;
	n.textContent = String(k);
	app.classList.toggle('hot');
});
