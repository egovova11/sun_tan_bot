CREATE TABLE IF NOT EXISTS levels
(
    id         INTEGER NOT NULL PRIMARY KEY,
    backM      REAL,
    frontM     REAL,
    leftSideM  REAL,
    rightSideM REAL,
    shadeM     INTEGER
);

INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (1, 1.5, 1.5, 1, 1, 3);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (2, 2, 2, 1, 1, 3);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (3, 3, 3, 1.5, 1.5, 5);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (4, 5, 5, 2.5, 2.5, 5);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (5, 7, 7, 3, 3, 7);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (6, 9, 9, 5, 5, 10);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (7, 12, 12, 7, 7, 10);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (8, 15, 15, 10, 10, 10);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (9, 20, 20, 15, 15, 15);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (10, 25, 25, 20, 20, 20);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (11, 35, 35, 25, 25, 30);
INSERT OR IGNORE INTO levels (id, backM, frontM, leftSideM, rightSideM, shadeM) VALUES (12, 45, 45, 30, 30, 40);
