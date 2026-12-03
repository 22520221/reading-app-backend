require("dotenv").config();

const sql = require("mssql");

const config = {
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    server: process.env.DB_SERVER || "localhost",
    database: process.env.DB_NAME || "ReadingAppDB",
    port: parseInt(process.env.DB_PORT, 10) || 1433,

    options: {
        encrypt: false,
        trustServerCertificate: true
    },

    pool: {
        max: 10,
        min: 0,
        idleTimeoutMillis: 30000
    },

    connectionTimeout: 15000,
    requestTimeout: 15000
};

const pool = new sql.ConnectionPool(config);

const poolConnect = pool.connect()
    .then(() => {
        console.log("Ket noi MSSQL thanh cong!");
    })
    .catch((error) => {
        console.error("Loi ket noi MSSQL:", error.message);
    });

module.exports = {
    sql,
    pool,
    poolConnect
};
