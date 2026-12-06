//Scrubber FSM, reads and writes require starve timers, and take priority over user when timers expire.
module memory_scrubber
#(
    parameter ADDR_WIDTH = 4,
    parameter DEPTH = (1<<ADDR_WIDTH),
    //Regular interval scrubbing, prevent errors accumulating to be irreversible
    parameter SCRUB_INTERVAL_CYCLES = 10,
    //User has priority for reads and writes, but if we wait too long during active scrubbing,
    //then scrubber takes priority using starve limit
    parameter SCRUB_STARVE_LIMIT = 5
)
(
    input logic clk,
    input logic reset,

    //normal user activity from top level memory
    input logic user_read_en,
    input logic user_write_en,

    //decoder status from top level after scrub read/check
    input logic scrub_single_error,
    input logic scrub_double_error,

    //control outputs to top level memory
    output logic scrub_read_req,
    output logic scrub_writeback_req,
    output logic [ADDR_WIDTH-1:0] scrub_addr,

    //status outputs
    output logic scrub_active,
    output logic scrub_done,
    output logic uncorrectable_error_seen,
    output logic [ADDR_WIDTH-1:0] last_uncorrectable_addr
);

    typedef enum logic [2:0]
    {
        SCRUB_IDLE,
        SCRUB_READ,
        SCRUB_CHECK,
        SCRUB_WRITEBACK,
        SCRUB_NEXT
    } scrub_state_t;

    scrub_state_t scrub_state;

    logic user_busy;
    logic scrub_timer_expired;
    logic starve_timer_expired;
    logic scrub_pending;
    logic [$clog2(SCRUB_INTERVAL_CYCLES+1)-1:0] scrub_timer;
    logic [$clog2(SCRUB_STARVE_LIMIT+1)-1:0] starve_timer;

    always_comb
    begin
        user_busy = user_read_en||user_write_en;
        scrub_timer_expired = (scrub_timer>=SCRUB_INTERVAL_CYCLES-1);
        starve_timer_expired = (starve_timer>=SCRUB_STARVE_LIMIT-1);
    end

    always_ff @(posedge clk)
    begin
        if(reset)
        begin
            scrub_state <= SCRUB_IDLE;
            scrub_addr <= '0;
            scrub_timer <= '0;
            starve_timer <= '0;
            scrub_pending <= 1'b0;
            scrub_read_req <= 1'b0;
            scrub_writeback_req <= 1'b0;
            scrub_active <= 1'b0;
            scrub_done <= 1'b0;
            uncorrectable_error_seen <= 1'b0;
            last_uncorrectable_addr <= '0;
        end
        else
        begin
            //one cycle pulse defaults
            scrub_read_req <= 1'b0;
            scrub_writeback_req <= 1'b0;
            scrub_done <= 1'b0;

            case(scrub_state)

                SCRUB_IDLE:
                begin
                //For higher level module to indicate scrub active
                    scrub_active <= 1'b0;

                    if(scrub_pending)
                    begin
                    //if user not busy, start scrubbing
                    //if starve timer has expired but user still busy, take priority over user
                        if(user_busy&&!starve_timer_expired)
                        begin
                            starve_timer <= starve_timer+1'b1;
                        end
                        else
                        begin
                            scrub_pending <= 1'b0;
                            starve_timer <= '0;
                            scrub_active <= 1'b1;
                            scrub_state <= SCRUB_READ;
                        end
                    end
                    else if(scrub_timer_expired)
                    begin
                        scrub_timer <= '0;
                        //user busy but scrub timer expired, set scrub_pending and wait starve_timer
                        if(user_busy)
                        begin
                            scrub_pending <= 1'b1;
                            starve_timer <= '0;
                        end
                        else
                        begin
                            scrub_active <= 1'b1;
                            starve_timer <= '0;
                            scrub_state <= SCRUB_READ;
                        end
                    end
                    else
                    begin
                        scrub_timer <= scrub_timer+1'b1;
                        starve_timer <= '0;
                    end
                end

                SCRUB_READ:
                begin
                    scrub_active <= 1'b1;

                    //if user not busy then take action
                    //or if starve_timer_expired then take priority
                    if(user_busy&&!starve_timer_expired)
                    begin
                        starve_timer <= starve_timer+1'b1;
                    end
                    else
                    begin
                        scrub_read_req <= 1'b1;
                        starve_timer <= '0;
                        scrub_state <= SCRUB_CHECK;
                    end
                end

                SCRUB_CHECK:
                begin
                    scrub_active <= 1'b1;
                    //set double error flags if double error
                    //fix if single error (write)
                    //next adress if no error
                    if(scrub_double_error)
                    begin
                        uncorrectable_error_seen <= 1'b1;
                        last_uncorrectable_addr <= scrub_addr;
                        scrub_state <= SCRUB_NEXT;
                    end
                    else if(scrub_single_error)
                    begin
                        scrub_state <= SCRUB_WRITEBACK;
                    end
                    else
                    begin
                        scrub_state <= SCRUB_NEXT;
                    end
                end
                //write back fixed data
                SCRUB_WRITEBACK:
                begin
                    scrub_active <= 1'b1;
                    if(user_busy&&!starve_timer_expired)
                    begin
                        starve_timer <= starve_timer+1'b1;
                    end
                    else
                    begin
                        scrub_writeback_req <= 1'b1;
                        starve_timer <= '0;
                        scrub_state <= SCRUB_NEXT;
                    end
                end

                SCRUB_NEXT:
                begin
                    scrub_active <= 1'b1;

                    //reset on last address
                    if(scrub_addr==DEPTH-1)
                    begin
                        scrub_addr <= '0;
                        scrub_timer <= '0;
                        starve_timer <= '0;
                        scrub_pending <= 1'b0;
                        scrub_active <= 1'b0;
                        scrub_done <= 1'b1;
                        scrub_state <= SCRUB_IDLE;
                    end
                    //go to next adress
                    else
                    begin
                        scrub_addr <= scrub_addr+1'b1;
                        scrub_state <= SCRUB_READ;
                    end
                end

                default:
                begin
                    scrub_state <= SCRUB_IDLE;
                    scrub_active <= 1'b0;
                    scrub_pending <= 1'b0;
                    scrub_read_req <= 1'b0;
                    scrub_writeback_req <= 1'b0;
                    scrub_done <= 1'b0;
                end

            endcase
        end
    end

endmodule