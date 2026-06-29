-- =========================================================================
-- HỆ THỐNG QUẢN LÝ ORDER - SELF RESTAURANT
-- SCRIPT KHỞI TẠO CƠ SỞ DỮ LIỆU MYSQL (BẢN ĐẦY ĐỦ CHI TIẾT & NÂNG CAO)
-- Tích hợp: Ràng buộc toàn vẹn, Chỉ mục, Khung nhìn, Bộ kích hoạt & Thủ tục
-- =========================================================================

DROP DATABASE IF EXISTS SelfRestaurant;
CREATE DATABASE SelfRestaurant DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE SelfRestaurant;

-- =========================================================================
-- PHẦN 1: ĐỊNH NGHĨA CẤU TRÚC CÁC BẢNG (TABLES) & RÀNG BUỘC (CONSTRAINTS)
-- =========================================================================

-- 1. Bảng Hệ thống Quản lý (Lưu trữ thông tin Admin) [cite: 262]
CREATE TABLE HeThongQuanLy (
    maQL VARCHAR(20) NOT NULL,
    tenQL VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    CONSTRAINT PK_HeThongQuanLy PRIMARY KEY (maQL)
) ENGINE=InnoDB;

-- 2. Bảng Khách Hàng (Đại diện định danh thiết bị/vị trí bàn ăn tại nhà hàng) [cite: 14, 260]
CREATE TABLE KhachHang (
    maKH VARCHAR(20) NOT NULL,
    tenKH VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    thongTinLienHe VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
    CONSTRAINT PK_KhachHang PRIMARY KEY (maKH)
) ENGINE=InnoDB;

-- 3. Bảng Nhân Viên Bếp [cite: 264]
CREATE TABLE NhanVienBep (
    maNV VARCHAR(20) NOT NULL,
    tenNV VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    CONSTRAINT PK_NhanVienBep PRIMARY KEY (maNV)
) ENGINE=InnoDB;

-- 4. Bảng Menu (Lưu trữ danh mục thực đơn tổng quát) [cite: 266]
CREATE TABLE Menu (
    maMenu VARCHAR(20) NOT NULL,
    tenMenu VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
    CONSTRAINT PK_Menu PRIMARY KEY (maMenu)
) ENGINE=InnoDB;

-- 5. Bảng Món Ăn (Lưu trữ chi tiết các món ăn trong hệ thống) [cite: 268]
CREATE TABLE MonAn (
    maMon VARCHAR(20) NOT NULL,
    maMenu VARCHAR(20) NULL,
    tenMon VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    moTa VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL,
    gia DECIMAL(10,2) NOT NULL,
    conHang TINYINT(1) NOT NULL DEFAULT 1, -- 1: Còn hàng (Available), 0: Hết hàng (Out of stock) [cite: 44, 269]
    loaiMon VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL,
    CONSTRAINT PK_MonAn PRIMARY KEY (maMon),
    CONSTRAINT FK_MonAn_Menu FOREIGN KEY (maMenu) REFERENCES Menu(maMenu) ON DELETE SET NULL,
    CONSTRAINT CK_MonAn_Gia CHECK (gia >= 0),
    CONSTRAINT CK_MonAn_TrangThai CHECK (conHang IN (0, 1))
) ENGINE=InnoDB;

-- 6. Bảng Đơn Hàng (Quản lý thông tin tổng quát của các yêu cầu đặt món) [cite: 270]
CREATE TABLE DonHang (
    maDH VARCHAR(20) NOT NULL,
    maKH VARCHAR(20) NOT NULL,
    maMenu VARCHAR(20) NULL,
    ngayDat DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    trangThaiDH VARCHAR(50) NOT NULL DEFAULT 'pending', -- pending, cooking, ready, completed, canceled, issue [cite: 91]
    tongTien DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    CONSTRAINT PK_DonHang PRIMARY KEY (maDH),
    CONSTRAINT FK_DonHang_KhachHang FOREIGN KEY (maKH) REFERENCES KhachHang(maKH) ON DELETE RESTRICT,
    CONSTRAINT FK_DonHang_Menu FOREIGN KEY (maMenu) REFERENCES Menu(maMenu) ON DELETE SET NULL,
    CONSTRAINT CK_DonHang_TrangThai CHECK (trangThaiDH IN ('pending', 'cooking', 'ready', 'completed', 'canceled', 'issue')),
    CONSTRAINT CK_DonHang_TongTien CHECK (tongTien >= 0)
) ENGINE=InnoDB;

-- 7. Bảng Chi Tiết Đơn Hàng (Liên kết N-N giữa Đơn hàng và Món ăn) [cite: 92, 272]
CREATE TABLE ChiTietDonHang (
    maCTDH VARCHAR(20) NOT NULL,
    maDH VARCHAR(20) NOT NULL,
    maMon VARCHAR(20) NOT NULL,
    soLuong INT NOT NULL,
    yCauDacBiet VARCHAR(200) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL, -- ít đá, không hành, thêm cay... [cite: 116, 273]
    trangThaiCT VARCHAR(50) NOT NULL DEFAULT 'pending', -- pending, cooking, ready, issue [cite: 154]
    CONSTRAINT PK_ChiTietDonHang PRIMARY KEY (maCTDH),
    CONSTRAINT FK_ChiTiet_DonHang FOREIGN KEY (maDH) REFERENCES DonHang(maDH) ON DELETE CASCADE,
    CONSTRAINT FK_ChiTiet_MonAn FOREIGN KEY (maMon) REFERENCES MonAn(maMon) ON DELETE RESTRICT,
    CONSTRAINT CK_ChiTiet_SoLuong CHECK (soLuong > 0),
    CONSTRAINT CK_ChiTiet_TrangThai CHECK (trangThaiCT IN ('pending', 'cooking', 'ready', 'issue'))
) ENGINE=InnoDB;


-- =========================================================================
-- PHẦN 2: THIẾT KẾ HỆ THỐNG CHỈ MỤC (INDEXES) TỐI ƯU HIỆU NĂNG QUERY
-- Đảm bảo đáp ứng yêu cầu phi chức năng: Thời gian phản hồi < 1.5 giây 
-- =========================================================================

-- Tối ưu hóa bộ lọc danh mục món ăn và kiểm tra trạng thái còn/hết của Kiosk khách hàng [cite: 102]
CREATE INDEX idx_monan_loaimon_status ON MonAn(loaiMon, conHang);

-- Tối ưu hóa tiến trình hiển thị và đồng bộ trạng thái đơn hàng theo thời gian thực cho Bàn ăn [cite: 79]
CREATE INDEX idx_donhang_khachhang_trangthai ON DonHang(maKH, trangThaiDH);

-- Tối ưu hóa việc lọc danh sách các đơn hàng cần chế biến theo thứ tự thời gian tại màn hình Bếp [cite: 45, 46]
CREATE INDEX idx_donhang_ngaydat_trangthai ON DonHang(ngayDat, trangThaiDH);


-- =========================================================================
-- PHẦN 3: ĐỊNH NGHĨA CÁC KHUNG NHÌN (VIEWS) PHỤC VỤ THỐNG KÊ & HIỂN THỊ
-- =========================================================================

-- Khung nhìn 1: Danh sách thực đơn hoạt động hiển thị cho khách hàng (UC_03) [cite: 37, 101]
CREATE VIEW v_ThucDonHienTai AS
SELECT maMon, tenMon, loaiMon, gia, moTa, conHang
FROM MonAn
WHERE conHang = 1;

-- Khung nhìn 2: Danh sách đơn hàng đang hoạt động cần Bếp xử lý (UC_06) [cite: 45, 107]
CREATE VIEW v_DonBepKichHoat AS
SELECT dh.maDH, kh.tenKH AS viTriBan, dh.ngayDat, dh.trangThaiDH
FROM DonHang dh
JOIN KhachHang kh ON dh.maKH = kh.maKH
WHERE dh.trangThaiDH IN ('pending', 'cooking', 'issue')
ORDER BY dh.ngayDat ASC;

-- Khung nhìn 3: Thống kê doanh số và doanh thu các món bán chạy (Phục vụ biểu đồ Admin - UC_11) [cite: 50, 81]
CREATE VIEW v_ThongKeMonBanChay AS
SELECT m.maMon, m.tenMon, m.loaiMon, 
       SUM(ct.soLuong) AS tongSoLuongBan, 
       SUM(ct.soLuong * m.gia) AS doanhThuChuaThue
FROM ChiTietDonHang ct
JOIN MonAn m ON ct.maMon = m.maMon
JOIN DonHang dh ON ct.maDH = dh.maDH
WHERE dh.trangThaiDH = 'completed'
GROUP BY m.maMon, m.tenMon, m.loaiMon
ORDER BY tongSoLuongBan DESC;


-- =========================================================================
-- PHẦN 4: ĐỊNH NGHĨA BỘ KÍCH HOẠT (TRIGGERS) RÀNG BUỘC NGHIỆP VỤ TỰ ĐỘNG
-- =========================================================================

-- Trigger 1 & 2 & 3: Tự động cập nhật tổng tiền hóa đơn (Đã gồm 8% thuế VAT) khi thay đổi Chi tiết đơn hàng (UC_08) 
DELIMITER $$
CREATE TRIGGER tg_CapNhatTongTien_Insert
AFTER INSERT ON ChiTietDonHang
FOR EACH ROW
BEGIN
    DECLARE v_subtotal DECIMAL(12,2);
    SELECT IFNULL(SUM(ct.soLuong * m.gia), 0) INTO v_subtotal
    FROM ChiTietDonHang ct
    JOIN MonAn m ON ct.maMon = m.maMon
    WHERE ct.maDH = NEW.maDH;
    
    UPDATE DonHang SET tongTien = ROUND(v_subtotal * 1.08, 0) WHERE maDH = NEW.maDH;
END$$

CREATE TRIGGER tg_CapNhatTongTien_Update
AFTER UPDATE ON ChiTietDonHang
FOR EACH ROW
BEGIN
    DECLARE v_subtotal DECIMAL(12,2);
    SELECT IFNULL(SUM(ct.soLuong * m.gia), 0) INTO v_subtotal
    FROM ChiTietDonHang ct
    JOIN MonAn m ON ct.maMon = m.maMon
    WHERE ct.maDH = NEW.maDH;
    
    UPDATE DonHang SET tongTien = ROUND(v_subtotal * 1.08, 0) WHERE maDH = NEW.maDH;
END$$

CREATE TRIGGER tg_CapNhatTongTien_Delete
AFTER DELETE ON ChiTietDonHang
FOR EACH ROW
BEGIN
    DECLARE v_subtotal DECIMAL(12,2);
    SELECT IFNULL(SUM(ct.soLuong * m.gia), 0) INTO v_subtotal
    FROM ChiTietDonHang ct
    JOIN MonAn m ON ct.maMon = m.maMon
    WHERE ct.maDH = OLD.maDH;
    
    UPDATE DonHang SET tongTien = ROUND(v_subtotal * 1.08, 0) WHERE maDH = OLD.maDH;
END$$
DELIMITER ;

-- Trigger 4: Ngăn chặn xóa cứng (Hard Delete) món ăn khi đang nằm trong các đơn hàng chưa hoàn thành (UC_13 / Luồng ngoại lệ A1) 
DELIMITER $$
CREATE TRIGGER tg_KiemTraTruocXoaMonAn
BEFORE DELETE ON MonAn
FOR EACH ROW
BEGIN
    DECLARE v_active_orders INT;
    SELECT COUNT(*) INTO v_active_orders
    FROM ChiTietDonHang ct
    JOIN DonHang dh ON ct.maDH = dh.maDH
    WHERE ct.maMon = OLD.maMon AND dh.trangThaiDH IN ('pending', 'cooking');
    
    IF v_active_orders > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'LỖI HỆ THỐNG: Món ăn đang nằm trong các đơn hàng chờ duyệt hoặc đang nấu. Không được xóa cứng!';
    END IF;
END$$
DELIMITER ;


-- =========================================================================
-- PHẦN 5: THỦ TỤC LƯU TRỮ (STORED PROCEDURES) ĐIỀU KHIỂN NGHIỆP VỤ HỆ THỐNG
-- =========================================================================

-- Thủ tục 1: Xử lý xóa món ăn thông minh theo UC_13 (Tự động chuyển Soft Delete nếu bị ràng buộc) 
DELIMITER $$
CREATE PROCEDURE sp_XoaHoacAnMonAn(IN p_maMon VARCHAR(20))
BEGIN
    DECLARE v_active_orders INT;
    SELECT COUNT(*) INTO v_active_orders
    FROM ChiTietDonHang ct
    JOIN DonHang dh ON ct.maDH = dh.maDH
    WHERE ct.maMon = p_maMon AND dh.trangThaiDH IN ('pending', 'cooking');
    
    IF v_active_orders > 0 THEN
        UPDATE MonAn SET conHang = 0 WHERE maMon = p_maMon;
        SELECT 'CẢNH BÁO: Món ăn đang có đơn chờ/đang nấu. Hệ thống tự động chuyển sang trạng thái ẨN (Soft Delete).' AS KetQuaXuly;
    ELSE
        DELETE FROM MonAn WHERE maMon = p_maMon;
        SELECT 'THÀNH CÔNG: Món ăn không vướng ràng buộc đơn hàng hoạt động, đã xóa hoàn toàn khỏi CSDL.' AS KetQuaXuly;
    END IF;
END$$
DELIMITER ;

-- Thủ tục 2: Thực hiện đổi bàn ăn nhanh chóng cho Khách hàng (UC_05 mở rộng)
DELIMITER $$
CREATE PROCEDURE sp_ChuyenBanAn(IN p_maDH VARCHAR(20), IN p_maKH_Moi VARCHAR(20))
BEGIN
    IF EXISTS (SELECT 1 FROM DonHang WHERE maDH = p_maDH AND trangThaiDH IN ('pending', 'cooking')) THEN
        UPDATE DonHang SET maKH = p_maKH_Moi WHERE maDH = p_maDH;
        SELECT 'THÀNH CÔNG: Đã chuyển toàn bộ đơn hàng sang vị trí bàn mới.' AS KetQua;
    ELSE
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'LỖI: Đơn hàng không ở trạng thái xử lý hoạt động hoặc đã hoàn tất, không thể đổi bàn!';
    END IF;
END$$
DELIMITER ;


-- =========================================================================
-- PHẦN 6: BỘ DỮ LIỆU MẪU ĐẦY ĐỦ (MOCK DATA) ĐỂ KIỂM THỬ 
-- (Được đồng bộ chuẩn hóa từ mảng MENU_DATA và orders của file giao diện HTML)
-- =========================================================================

-- Khởi tạo dữ liệu Quản lý & Nhân viên bếp trong TaskSheet [cite: 284]
INSERT INTO HeThongQuanLy (maQL, tenQL) VALUES 
('QL01', 'Trần Phương Nam'),
('QL02', 'Lô Thanh Tú');

INSERT INTO NhanVienBep (maNV, tenNV) VALUES 
('NVB01', 'Nguyễn Hữu Hưng'),
('NVB02', 'Nguyễn Phan Hiển'),
('NVB03', 'Trần Minh Nhật');

-- Khởi tạo dữ liệu danh sách Bàn ăn (Tương ứng 20 bàn trong vòng lặp giao diện HTML)
INSERT INTO KhachHang (maKH, tenKH, thongTinLienHe) VALUES 
('BAN01', 'Bàn 1', 'Kiosk Tablet Bàn 1'),
('BAN02', 'Bàn 2', 'Kiosk Tablet Bàn 2'),
('BAN03', 'Bàn 3', 'Kiosk Tablet Bàn 3'),
('BAN04', 'Bàn 4', 'Kiosk Tablet Bàn 4'),
('BAN05', 'Bàn 5', 'Kiosk Tablet Bàn 5'),
('BAN06', 'Bàn 6', 'Kiosk Tablet Bàn 6'),
('BAN07', 'Bàn 7', 'Kiosk Tablet Bàn 7'),
('BAN08', 'Bàn 8', 'Kiosk Tablet Bàn 8'),
('BAN09', 'Bàn 9', 'Kiosk Tablet Bàn 9'),
('BAN10', 'Bàn 10', 'Kiosk Tablet Bàn 10');

-- Khởi tạo Menu tổng
INSERT INTO Menu (maMenu, tenMenu) VALUES 
('MENU_01', 'Thực Đơn Ngày Hôm Nay');

-- Đổ toàn bộ 12 món ăn chính thức từ MENU_DATA của file HTML vào CSDL
INSERT INTO MonAn (maMon, maMenu, tenMon, moTa, gia, conHang, loaiMon) VALUES 
('M01', 'MENU_01', 'Phở bò tái', '🍜 Nước dùng ngọt thanh xương hầm', 65000.00, 1, 'Món chính'),
('M02', 'MENU_01', 'Bún bò Huế', '🥣 Hương vị cố đô cay nồng đậm đà', 60000.00, 1, 'Món chính'),
('M03', 'MENU_01', 'Cơm rang hải sản', '🍛 Cơm chiên tơi xốp, mực tôm tươi băm', 75000.00, 1, 'Món chính'),
('M04', 'MENU_01', 'Gỏi cuốn tôm thịt', '🫔 Ăn kèm sốt tương đen béo ngậy', 45000.00, 1, 'Khai vị'),
('M05', 'MENU_01', 'Chả giò chiên', '🥢 Giòn tan rụm vỏ ngoài (Món tạm hết)', 40000.00, 0, 'Khai vị'), -- Trạng thái hết hàng (false/0) theo file giao diện
('M06', 'MENU_01', 'Canh chua cá lóc', '🍲 Đậm đà hương vị miền Tây Nam Bộ', 55000.00, 1, 'Canh'),
('M07', 'MENU_01', 'Nước ép cam', '🍊 Cam sành nguyên chất mọng nước', 30000.00, 1, 'Đồ uống'),
('M08', 'MENU_01', 'Trà sữa trân châu', '🧋 Vị trà đậm đà kèm trân châu đường đen', 35000.00, 1, 'Đồ uống'),
('M09', 'MENU_01', 'Cà phê sữa đá', '☕ Cà phê phin truyền thống đậm vị Việt', 25000.00, 1, 'Đồ uống'),
('M10', 'MENU_01', 'Bánh flan', '🍮 Trứng sữa mềm mịn béo ngậy', 20000.00, 1, 'Tráng miệng'),
('M11', 'MENU_01', 'Kem dừa', '🍦 Kem cốt dừa mát lạnh đựng quả dừa tươi', 25000.00, 1, 'Tráng miệng'),
('M12', 'MENU_01', 'Mì Ý sốt bò bằm', '🍝 Sốt cà chua bò băm kiểu Bologna', 80000.00, 1, 'Món chính');

-- Khởi tạo Đơn Hàng Mẫu #0001 từ Bàn 3 (Đang nấu - cooking)
INSERT INTO DonHang (maDH, maKH, maMenu, ngayDat, trangThaiDH) VALUES 
('#0001', 'BAN03', 'MENU_01', DATE_SUB(NOW(), INTERVAL 8 MINUTE), 'cooking');

-- Thêm chi tiết cho Đơn hàng #0001 (Kích hoạt bộ tính tiền tự động từ Trigger)
INSERT INTO ChiTietDonHang (maCTDH, maDH, maMon, soLuong, yCauDacBiet, trangThaiCT) VALUES 
('CT001_1', '#0001', 'M01', 2, 'Ít hành', 'cooking'),
('CT001_2', '#0001', 'M07', 2, '', 'ready');

-- Khởi tạo Đơn Hàng Mẫu #0002 từ Bàn 7 (Chờ xử lý - pending)
INSERT INTO DonHang (maDH, maKH, maMenu, ngayDat, trangThaiDH) VALUES 
('#0002', 'BAN07', 'MENU_01', DATE_SUB(NOW(), INTERVAL 3 MINUTE), 'pending');

-- Thêm chi tiết cho Đơn hàng #0002
INSERT INTO ChiTietDonHang (maCTDH, maDH, maMon, soLuong, yCauDacBiet, trangThaiCT) VALUES 
('CT002_1', '#0002', 'M03', 1, 'Không cay', 'pending'),
('CT002_2', '#0002', 'M08', 1, 'Ít đường', 'pending');

-- Khởi tạo thêm 1 Đơn hàng đã Hoàn Thành (#0003) để kiểm thử chức năng thống kê (View 3)
INSERT INTO DonHang (maDH, maKH, maMenu, ngayDat, trangThaiDH) VALUES 
('#0003', 'BAN01', 'MENU_01', DATE_SUB(NOW(), INTERVAL 1 HOUR), 'completed');

INSERT INTO ChiTietDonHang (maCTDH, maDH, maMon, soLuong, yCauDacBiet, trangThaiCT) VALUES 
('CT003_1', '#0003', 'M12', 3, 'Nhiều sốt', 'ready'),
('CT003_2', '#0003', 'M04', 2, '', 'ready'),
('CT003_3', '#0003', 'M09', 3, 'Nhiều sữa', 'ready');