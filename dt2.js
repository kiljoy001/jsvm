var d = new Date(1700000000000);
print(d.toISOString());
print(d.getUTCFullYear() + "-" + (d.getUTCMonth() + 1) + "-" + d.getUTCDate());
print(Date.parse("2020-01-01") / 1000);
print(new Date("2020-01-01").toISOString());
