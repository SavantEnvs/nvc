entity top is
end entity;

architecture test of top is
    signal x : integer;
begin

    x <= 1;
    x <= 2;             -- Error, this used to be detected statically

end architecture;
