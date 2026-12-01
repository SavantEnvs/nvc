entity top is
    generic (
        I : integer;
        S : string );
end entity;

architecture test of top is
begin

    process is
    begin
        assert I = integer'value(S);
        wait;
    end process;

end architecture;
