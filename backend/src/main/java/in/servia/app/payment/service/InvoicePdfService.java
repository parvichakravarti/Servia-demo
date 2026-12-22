package in.servia.app.payment.service;

import in.servia.app.payment.entity.DemoInvoiceEntity;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.PDPageContentStream;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.apache.pdfbox.pdmodel.font.PDType1Font;
import org.apache.pdfbox.pdmodel.font.Standard14Fonts;
import org.springframework.stereotype.Service;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;

@Service
public class InvoicePdfService {

    private static final DateTimeFormatter FMT = DateTimeFormatter.ofPattern("dd MMM yyyy HH:mm")
            .withZone(ZoneId.of("Asia/Kolkata"));

    public byte[] renderInvoicePdf(DemoInvoiceEntity invoice, String bookingNumber, String address) {
        try (PDDocument doc = new PDDocument(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            PDPage page = new PDPage(PDRectangle.A4);
            doc.addPage(page);

            PDType1Font bold = new PDType1Font(Standard14Fonts.FontName.HELVETICA_BOLD);
            PDType1Font regular = new PDType1Font(Standard14Fonts.FontName.HELVETICA);

            try (PDPageContentStream cs = new PDPageContentStream(doc, page)) {
                float y = 780;
                cs.beginText();
                cs.setFont(bold, 20);
                cs.newLineAtOffset(50, y);
                cs.showText("SERVIA HOME SERVICES");
                cs.endText();

                y -= 22;
                cs.beginText();
                cs.setFont(bold, 11);
                cs.newLineAtOffset(50, y);
                cs.showText(invoice.getDemoLabel());
                cs.endText();

                y -= 28;
                y = line(cs, regular, 10, 50, y, "Invoice Number: " + invoice.getInvoiceNumber());
                y = line(cs, regular, 10, 50, y, "Booking Number: " + bookingNumber + "  (" + invoice.getBookingId() + ")");
                y = line(cs, regular, 10, 50, y, "Issued At: " + FMT.format(invoice.getIssuedAt()));
                y = line(cs, regular, 10, 50, y, "Customer: " + safe(invoice.getCustomerName()));
                y = line(cs, regular, 10, 50, y, "Service Partner: " + safe(invoice.getProviderName() == null ? "Assigned Partner" : invoice.getProviderName()));
                y = line(cs, regular, 10, 50, y, "Address: " + safe(address));

                y -= 18;
                cs.moveTo(50, y);
                cs.lineTo(545, y);
                cs.stroke();

                y -= 22;
                y = line(cs, bold, 11, 50, y, "Itemized Summary (DEMO / TEST MODE)");
                y = line(cs, regular, 10, 50, y, "Service: " + safe(invoice.getServiceName()));
                y = line(cs, regular, 10, 50, y, "Subtotal: INR " + invoice.getSubtotalAmount());
                y = line(cs, regular, 10, 50, y, "Discount: - INR " + invoice.getDiscountAmount());
                y = line(cs, regular, 10, 50, y, "Simulated Tax (" + invoice.getTaxRatePercent() + "% GST): INR " + invoice.getTaxAmount());

                y -= 8;
                cs.moveTo(50, y);
                cs.lineTo(545, y);
                cs.stroke();

                y -= 22;
                y = line(cs, bold, 13, 50, y, "Total Demo Amount: INR " + invoice.getTotalAmount());

                y -= 30;
                line(cs, regular, 9, 50, y, "Notice: Generated in DEMO / TEST MODE. No real money or tax filing occurred.");
            }

            doc.save(out);
            return out.toByteArray();
        } catch (IOException e) {
            throw new IllegalStateException("Failed to generate invoice PDF", e);
        }
    }

    private float line(PDPageContentStream cs, PDType1Font font, int size, float x, float y, String text) throws IOException {
        cs.beginText();
        cs.setFont(font, size);
        cs.newLineAtOffset(x, y);
        cs.showText(text);
        cs.endText();
        return y - (size + 8);
    }

    private String safe(String raw) {
        if (raw == null) return "";
        return raw.replaceAll("[^\\x20-\\x7E]", " ");
    }
}
