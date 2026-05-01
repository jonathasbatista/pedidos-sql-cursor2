CREATE TABLE clientes (
    codigoComprador INT PRIMARY KEY,
    nomeComprador VARCHAR(100),
    email VARCHAR(50)
);

CREATE TABLE produtos (
    SKU VARCHAR(30) PRIMARY KEY,
    UPC VARCHAR(30),
    nomeProduto VARCHAR(50)
);

CREATE TABLE pedidos (
    codigoPedido VARCHAR(30) PRIMARY KEY,
    codigoComprador INT REFERENCES clientes(codigoComprador),
    dataPedido DATE,
    valorTotal DECIMAL(10, 2),
    frete DECIMAL(10, 2),
    status VARCHAR(20) DEFAULT 'Pendente'
);

CREATE TABLE compra (
    idCompra SERIAL PRIMARY KEY,
    codigoPedido VARCHAR(30) REFERENCES pedidos(codigoPedido),
    SKU VARCHAR(30) REFERENCES produtos(SKU),
    qtd INT,
    valorUnitario DECIMAL(10, 2)
);

CREATE TABLE expedicao (
    idExpedicao SERIAL PRIMARY KEY,
    codigoPedido VARCHAR(30) REFERENCES pedidos(codigoPedido),
    endereco VARCHAR(100),
    CEP VARCHAR(15),
    UF CHAR(2),
    pais VARCHAR(30)
);

CREATE TABLE estoque (
    SKU VARCHAR(30) PRIMARY KEY REFERENCES produtos(SKU),
    quantidade_disponivel INT
);

CREATE TEMP TABLE pedidos_temp (
    codigoPedido VARCHAR(30),
    dataPedido DATE,
    SKU VARCHAR(30),
    UPC VARCHAR(30),
    nomeProduto VARCHAR(50),
    qtd INT,
    valor VARCHAR(10), 
    frete VARCHAR(10), 
    email VARCHAR(50),
    codigoComprador INT,
    nomeComprador VARCHAR(50),
    endereco VARCHAR(100),
    CEP VARCHAR(15),
    UF CHAR(2),
    pais VARCHAR(30)
);

COPY pedidos_temp 
FROM 'D:/Users/Jonathas/Downloads/pedidos.txt' 
DELIMITER ';' 
CSV HEADER;

INSERT INTO clientes (codigoComprador, nomeComprador, email)
SELECT DISTINCT codigoComprador, nomeComprador, email
FROM pedidos_temp
WHERE codigoComprador NOT IN (SELECT codigoComprador FROM clientes);

INSERT INTO produtos (SKU, UPC, nomeProduto)
SELECT DISTINCT SKU, UPC, nomeProduto
FROM pedidos_temp
WHERE SKU NOT IN (SELECT SKU FROM produtos);

INSERT INTO estoque (SKU, quantidade_disponivel)
SELECT SKU, 50 FROM produtos 
WHERE SKU NOT IN (SELECT SKU FROM estoque);

INSERT INTO pedidos (codigoPedido, codigoComprador, dataPedido, valorTotal, frete)
SELECT 
    codigoPedido,
    codigoComprador,
    MAX(dataPedido),
    SUM(CAST(REPLACE(valor, ',', '.') AS DECIMAL(10,2)) * qtd) + 
    MAX(CAST(REPLACE(frete, ',', '.') AS DECIMAL(10,2))) AS valorTotal,
    MAX(CAST(REPLACE(frete, ',', '.') AS DECIMAL(10,2))) AS frete
FROM pedidos_temp
WHERE codigoPedido NOT IN (SELECT codigoPedido FROM pedidos)
GROUP BY codigoPedido, codigoComprador;

INSERT INTO compra (codigoPedido, SKU, qtd, valorUnitario)
SELECT 
    codigoPedido, 
    SKU, 
    qtd, 
    CAST(REPLACE(valor, ',', '.') AS DECIMAL(10,2))
FROM pedidos_temp;

INSERT INTO expedicao (codigoPedido, endereco, CEP, UF, pais)
SELECT DISTINCT 
    codigoPedido, endereco, CEP, UF, pais
FROM pedidos_temp
WHERE codigoPedido NOT IN (SELECT codigoPedido FROM expedicao);

DO $$
DECLARE
    cursor_pedidos CURSOR FOR 
        SELECT codigoPedido, valorTotal FROM pedidos 
        WHERE status = 'Pendente' 
        ORDER BY valorTotal DESC;
    reg RECORD;
    item RECORD;
    estoque_ok BOOLEAN;
BEGIN
    FOR reg IN cursor_pedidos LOOP
        estoque_ok := TRUE;

        FOR item IN (SELECT SKU, qtd FROM compra WHERE codigoPedido = reg.codigoPedido) LOOP
            IF (SELECT quantidade_disponivel FROM estoque WHERE SKU = item.SKU) < item.qtd THEN
                estoque_ok := FALSE;
            END IF;
        END LOOP;

        IF estoque_ok THEN
            FOR item IN (SELECT SKU, qtd FROM compra WHERE codigoPedido = reg.codigoPedido) LOOP
                UPDATE estoque 
                SET quantidade_disponivel = quantidade_disponivel - item.qtd 
                WHERE SKU = item.SKU;
            END LOOP;

            UPDATE pedidos 
            SET status = 'Atendido' 
            WHERE codigoPedido = reg.codigoPedido;

            RAISE NOTICE 'Pedido % ATENDIDO com sucesso.', reg.codigoPedido;
        ELSE
            RAISE NOTICE 'Pedido % NÃO ATENDIDO: Falha de estoque.', reg.codigoPedido;
        END IF;
    END LOOP;
END $$;