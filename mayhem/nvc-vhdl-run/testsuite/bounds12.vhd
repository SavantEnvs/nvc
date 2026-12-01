entity top is
end entity;

architecture test of top is
begin

    process is
    begin
        assert integer'value("hello") = 5;
        wait;
    end process;

end architecture;
