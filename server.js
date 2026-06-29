const express = require('express');
const mysql = require('mysql2/promise');
const cors = require('cors');

const app = express();
app.use(cors());
app.use(express.json());

// Cấu hình Database
const dbConfig = {
    host: 'localhost',
    port: 3306,
    user: 'root',       
    password: 'Sykett2006',       
    database: 'SelfRestaurant'
};

let pool;
async function initDB() {
    try {
        pool = await mysql.createPool(dbConfig);
        console.log('✅ Đã kết nối thành công tới MySQL: SelfRestaurant');
    } catch (error) {
        console.error('❌ Lỗi kết nối MySQL:', error.message);
    }
}
initDB();

// ================= API THỰC ĐƠN =================
app.get('/api/menu', async (req, res) => {
    try {
        const [rows] = await pool.query('SELECT maMon AS id, tenMon AS name, loaiMon AS cat, gia AS price, moTa AS emoji, conHang AS status FROM MonAn');
        const mappedData = rows.map(item => ({ ...item, price: parseFloat(item.price), status: item.status === 1 }));
        res.json(mappedData);
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.post('/api/menu/save', async (req, res) => {
    const { id, name, emoji, cat, price } = req.body;
    try {
        if (id) {
            await pool.query('UPDATE MonAn SET tenMon = ?, moTa = ?, loaiMon = ?, gia = ? WHERE maMon = ?', [name, emoji, cat, price, id]);
            res.json({ success: true, message: 'Cập nhật món ăn thành công!' });
        } else {
            const [countRows] = await pool.query('SELECT COUNT(*) AS total FROM MonAn');
            const newId = 'M' + String(countRows[0].total + 1).padStart(2, '0');
            await pool.query('INSERT INTO MonAn (maMon, maMenu, tenMon, moTa, gia, conHang, loaiMon) VALUES (?, "MENU_01", ?, ?, ?, 1, ?)', [newId, name, emoji, price, cat]);
            res.json({ success: true, message: 'Thêm món ăn mới thành công!' });
        }
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.put('/api/menu/toggle/:id', async (req, res) => {
    try {
        await pool.query('UPDATE MonAn SET conHang = ? WHERE maMon = ?', [req.body.status ? 1 : 0, req.params.id]);
        res.json({ success: true });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.delete('/api/menu/delete/:id', async (req, res) => {
    try {
        // Gọi Stored Procedure để xóa thông minh (trong file SQL đã định nghĩa)
        const [result] = await pool.query('CALL sp_XoaHoacAnMonAn(?)', [req.params.id]);
        const msg = result[0][0].KetQuaXuly;
        res.json({ success: true, message: msg });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

// ================= API ĐƠN HÀNG =================
app.get('/api/orders', async (req, res) => {
    try {
        // Lấy danh sách đơn hàng xếp theo thời gian tăng dần
        const [orders] = await pool.query('SELECT * FROM DonHang ORDER BY ngayDat ASC');
        const [details] = await pool.query(`
            SELECT c.maDH, c.maMon, m.tenMon, c.soLuong, m.gia, c.yCauDacBiet 
            FROM ChiTietDonHang c JOIN MonAn m ON c.maMon = m.maMon
        `);

        // Map chi tiết món ăn vào từng đơn hàng
        const formattedOrders = orders.map(o => {
            const items = details.filter(d => d.maDH === o.maDH).map(d => ({
                id: d.maMon,
                name: d.tenMon,
                qty: d.soLuong,
                price: parseFloat(d.gia),
                note: d.yCauDacBiet || ''
            }));
            
            return {
                id: o.maDH,
                table: 'Bàn ' + parseInt(o.maKH.replace('BAN', '')), // Chuyển BAN01 -> Bàn 1
                status: o.trangThaiDH,
                time: o.ngayDat,
                items: items
            };
        });
        res.json(formattedOrders);
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.post('/api/orders/add', async (req, res) => {
    const { table, items, total } = req.body;
    try {
        const maKH = 'BAN' + table.replace('Bàn ', '').padStart(2, '0'); // Bàn 1 -> BAN01
        const [countRows] = await pool.query('SELECT COUNT(*) AS total FROM DonHang');
        const newOrderId = '#' + String(countRows[0].total + 1).padStart(4, '0');
        
        await pool.query('INSERT INTO DonHang (maDH, maKH, ngayDat, trangThaiDH, tongTien) VALUES (?, ?, NOW(), "pending", ?)', [newOrderId, maKH, total]);

        for (let i = 0; i < items.length; i++) {
            const item = items[i];
            const ctId = newOrderId.replace('#', 'CT') + '_' + (i+1);
            await pool.query('INSERT INTO ChiTietDonHang (maCTDH, maDH, maMon, soLuong, yCauDacBiet, trangThaiCT) VALUES (?, ?, ?, ?, ?, "pending")', 
            [ctId, newOrderId, item.id, item.qty, item.note]);
        }
        res.json({ success: true, orderId: newOrderId });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.put('/api/orders/update-status', async (req, res) => {
    const { id, status } = req.body;
    try {
        await pool.query('UPDATE DonHang SET trangThaiDH = ? WHERE maDH = ?', [status, id]);
        res.json({ success: true });
    } catch (err) { res.status(500).json({ error: err.message }); }
});

app.listen(3000, () => { console.log('🚀 Backend API đang chạy tại: http://localhost:3000'); });