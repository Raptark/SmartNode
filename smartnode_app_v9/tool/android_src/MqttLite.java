package __PKG__;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.util.List;
import javax.net.ssl.SSLParameters;
import javax.net.ssl.SSLSocket;
import javax.net.ssl.SSLSocketFactory;

/** أصغر عميل MQTT 3.1.1: يتصل، يبعت الرسايل (QoS 1)، يستنى التأكيد، ويقفل. لمفاتيح شاشة الموبايل. */
public final class MqttLite {
    private MqttLite() {}

    public static void publish(String host, int port, boolean tls, String user, String pass, List<String[]> msgs) throws IOException {
        Socket s = new Socket();
        try {
            s.connect(new InetSocketAddress(host, port), 5000);
            s.setSoTimeout(5000);
            if (tls) {
                SSLSocket t = (SSLSocket) ((SSLSocketFactory) SSLSocketFactory.getDefault()).createSocket(s, host, port, true);
                SSLParameters p = t.getSSLParameters();
                p.setEndpointIdentificationAlgorithm("HTTPS"); // نتأكد إن الشهادة بتاعة السيرفر ده فعلًا
                t.setSSLParameters(p);
                t.startHandshake();
                s = t;
            }
            OutputStream out = s.getOutputStream();
            InputStream in = s.getInputStream();
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            str(b, "MQTT");
            b.write(4);
            boolean u = user != null && !user.isEmpty();
            b.write(0x02 | (u ? 0xC0 : 0));
            b.write(0);
            b.write(30);
            str(b, "snw-" + Long.toHexString(System.nanoTime()));
            if (u) { str(b, user); str(b, pass == null ? "" : pass); }
            send(out, 0x10, b.toByteArray());
            byte[] r = read(in, 0x20);
            if (r.length < 2 || r[1] != 0) throw new IOException("refused " + (r.length > 1 ? r[1] : -1));
            int id = 1;
            for (String[] m : msgs) {
                b.reset();
                str(b, m[0]);
                b.write(id >> 8);
                b.write(id & 255);
                b.write(m[1].getBytes(StandardCharsets.UTF_8));
                send(out, 0x32, b.toByteArray());
                read(in, 0x40);
                id++;
            }
            send(out, 0xE0, new byte[0]);
        } finally {
            s.close();
        }
    }

    private static void str(ByteArrayOutputStream b, String s) throws IOException {
        byte[] d = s.getBytes(StandardCharsets.UTF_8);
        b.write(d.length >> 8);
        b.write(d.length & 255);
        b.write(d);
    }

    private static void send(OutputStream out, int type, byte[] body) throws IOException {
        ByteArrayOutputStream p = new ByteArrayOutputStream();
        p.write(type);
        int n = body.length;
        do { int d = n % 128; n /= 128; p.write(n > 0 ? d | 128 : d); } while (n > 0);
        p.write(body);
        out.write(p.toByteArray());
        out.flush();
    }

    private static byte[] read(InputStream in, int want) throws IOException {
        while (true) {
            int type = in.read();
            if (type < 0) throw new IOException("closed");
            int len = 0, mul = 1, d;
            do { d = in.read(); if (d < 0) throw new IOException("closed"); len += (d & 127) * mul; mul *= 128; } while ((d & 128) != 0);
            byte[] b = new byte[len];
            int o = 0;
            while (o < len) { int k = in.read(b, o, len - o); if (k < 0) throw new IOException("closed"); o += k; }
            if ((type & 0xF0) == want) return b;
        }
    }
}
