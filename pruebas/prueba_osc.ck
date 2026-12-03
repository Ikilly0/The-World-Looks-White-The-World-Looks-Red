if (me.arg(0) == "rx") {
  OscIn i; OscMsg m; 47950 => i.port; i.addAddress("/t/a, s s s"); i.addAddress("/t/b, s");
  now + 4::second => time fin;
  while (now < fin) { i => now; while (i.recv(m)) <<< "RX", m.address, m.typetag >>>; }
} else {
  0.5::second => now;
  OscOut o; o.dest("127.0.0.1", 47950);
  o.start("/t/a").add("x").add("y").add("z").send();
  o.start("/t/b").add("solo").send();
  OscOut o2; o2.dest("127.0.0.1", 47950); o2.start("/t/b").add("dos").send();
  <<< "TX ok" >>>;
}
