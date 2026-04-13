USE mysqlproject;

SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore';
SELECT
SUM(bb.Runs_Scored) as Run_scoredbb,
COALESCE(SUM(er.Extra_Runs),0) As extra_run,
SUM(bb.Runs_Scored) + COALESCE(SUM(er.Extra_Runs),0) as Total_Run
FROM Ball_By_Ball bb
JOIN Matches m
ON bb.Match_Id = m.Match_Id
LEFT JOIN Extra_Runs er
ON bb.Match_Id= er.Match_Id AND
bb.Over_Id= er.Over_Id 
AND bb.Ball_Id= er.Ball_Id 
AND bb.Innings_No = er.Innings_No
WHERE m.Season_Id= 1 AND bb.Team_Batting = 3;

SELECT 
COUNT(*) as Players_above_25
FROM Player
WHERE DOB <= '1988-12-31';

select 
COUNT(*) AS matches_win
FROM Matches WHERE Season_ID =( select Season_ID FRom Season  WHERE  Season_Year= '2013')
AND Match_Winner = (SELECT Team_Id from Team WHERE Team_Name ='Royal Challengers Bangalore');

SELECT 
    p.Player_Name,
    player_stats.Striker,
    player_stats.runs_scored,
    player_stats.balls_faced,
    ROUND((player_stats.runs_scored * 100.0) / player_stats.balls_faced, 2) AS strike_rate
FROM (
    SELECT 
        bbb.Striker,
        COUNT(*) AS balls_faced,
        SUM(bbb.Runs_Scored) AS runs_scored
    FROM Ball_by_Ball bbb
    JOIN Matches m ON bbb.Match_Id = m.Match_Id
    WHERE m.Season_Id IN (
        SELECT Season_Id 
        FROM Season 
        ORDER BY Season_Year DESC 
        LIMIT 4
    )
   
    AND NOT EXISTS (
        SELECT 1 FROM Extra_Runs er
        WHERE er.Match_Id = bbb.Match_Id
        AND er.Over_Id = bbb.Over_Id
        AND er.Ball_Id = bbb.Ball_Id
        AND er.Innings_No = bbb.Innings_No
        AND er.Extra_Type_Id = (
            SELECT Extra_Id FROM Extra_Type WHERE Extra_Name = 'wides'
        )
    )
    GROUP BY bbb.Striker
    HAVING balls_faced > 0
) AS player_stats
JOIN Player p ON p.Player_Id = player_stats.Striker
ORDER BY strike_rate DESC
LIMIT 10;



SELECT 
    p.Player_Name,
    COUNT(DISTINCT CONCAT(bbb.Match_Id, '-', bbb.Innings_No)) AS innings_played,
    SUM(bbb.Runs_Scored) AS total_runs,
    ROUND(SUM(bbb.Runs_Scored) * 1.0 / COUNT(DISTINCT CONCAT(bbb.Match_Id, '-', bbb.Innings_No)), 2) AS average_runs
FROM Ball_by_Ball bbb
JOIN Player p ON bbb.Striker = p.Player_Id
GROUP BY p.Player_Id, p.Player_Name
ORDER BY average_runs DESC;

SELECT 
    p.Player_Name,
    COUNT(wt.Player_Out) AS total_wickets,
    COUNT(DISTINCT wt.Match_Id) AS matches_played,
    ROUND(COUNT(wt.Player_Out) * 1.0 / COUNT(DISTINCT wt.Match_Id), 2) AS avg_wickets_per_match
FROM Wicket_Taken wt
JOIN ball_by_ball b ON wt.Match_Id= b.Match_Id AND wt.Over_Id = b.Over_Id AND wt.Ball_Id = b.Ball_Id AND wt.Innings_No= b.Innings_No
JOIN Player p On b.bowler= p.Player_Id
GROUP BY p.Player_Id ,p.Player_Name
ORDER BY avg_wickets_per_match DESC;



Select
p.Player_Name,
COUNT(*) aS TOTAL_WICKETS,
COUNT(DISTINCT bb.Match_Id ) AS matches_played,
ROUND(COUNT(*)*1.0/ COUNT(DISTINCT bb.Match_Id ),2) as AVG_WICKET_PER_MATCH
FROM Ball_By_Ball bb
JOIN Wicket_taken wt
ON bb.Match_Id = wt.Match_Id
AND bb.Over_Id= wt.Over_id
AND bb.Innings_No= wt.Innings_No
AND bb.Ball_Id= wt.Ball_Id
JOIN Player p On bb.Bowler = p.Player_Id
Group by bb.Bowler, p.Player_Name
ORDER BY AVG_WICKET_PER_MATCH DESC;


CREATE TABLE rcb_record AS 
SELECT
m.Venue_id,
COUNT(*) AS Total_Matches,
SUM(CASE WHEN m.match_winner= t.Team_Id THEN 1 ELSE 0 END) AS Wins,
SUM(CASE WHEN m.Match_Winner!= t.team_Id AND (m.Team_1= t.team_id OR m.Team_2= t.Team_Id)THEN 1 ELSE 0 END) AS losses
FROM Matches m
JOIN Team t
ON t.Team_Name= 'Royal Challengers Bangalore'
WHERE m.Team_1= t.team_id OR m.Team_2= t.team_id
GROUP BY m.Venue_Id
ORDER BY Wins desc;


SELECT
bs.Bowling_skill AS bowling_style,
COUNT(*) as Total_Wickets
from wicket_taken wt
JOIN Ball_by_Ball bb ON 
    wt.Match_Id = bb.Match_Id AND 
    wt.Over_Id = bb.Over_Id AND 
    wt.Ball_Id = bb.Ball_Id AND 
    wt.Innings_No = bb.Innings_No
    JOIN Player p ON bb.Bowler = p.Player_Id
JOIN Bowling_Style bs ON p.Bowling_skill = bs.Bowling_Id
GROUP BY bs.Bowling_skill
ORDER BY Total_Wickets DESC;



WITH SeasonPerformance AS(
SELECT
t.Team_Name,
s.Season_Year,
bb.Team_Batting AS Team_id,
SUM(bb.Runs_Scored) as Total_Runs,
COUNT(wt.Match_Id) AS Total_wickets
FROM Ball_by_Ball bb
JOIN Matches m
ON bb.Match_Id= m.Match_Id
JOIN Season s ON m.Season_Id = s.Season_Id
JOIN Team t ON bb.Team_Bowling = t.Team_Id
LEFT JOIN Wicket_Taken wt ON
wt.Match_Id = bb.Match_Id AND 
        wt.Over_Id = bb.Over_Id AND 
        wt.Ball_Id = bb.Ball_Id AND 
        wt.Innings_No = bb.Innings_No
where wt.Player_Out IS NOT NULL
GROUP BY t.Team_Name, s.Season_Year,
bb.Team_Batting),

RANKEDPERFORMANCE AS (
SELECT
* ,
LAG(Total_Runs)OVER(PARTITION BY Team_Name ORDER BY Season_Year) As Prev_Runs,
LAG(Total_Wickets)OVER(PARTITION BY Team_Name ORDER BY Season_Year) As Prev_Wickets
From SeasonPerformance)
SELECT
Team_Name,
Season_Year,
Total_Runs,
Total_Wickets,
CASE 
when Prev_Runs IS NULL THEN 'No Previous Data'
WHEN Total_Runs > Prev_Runs and Total_Wickets> Prev_Wickets THEN 'IMPROVED'
when Total_Runs< Prev_Runs AND Total_Wickets < Prev_Wickets THEN 'Declined'
ELSE 'Mixed'
END AS Performance_vs_Previous_Season
FROM RANKEDPERFORMANCE
ORDER BY Team_Name, Season_Year;


SELECT
  pm.Team_Id,
  ROUND(SUM(CASE WHEN p.Batting_hand IN (1,2,3) THEN Runs_Scored ELSE 0 END) * 100.0 /
        NULLIF(SUM(bb.Runs_Scored), 0), 2) AS Top_Order_Contribution_Pct
FROM Ball_by_ball bb
JOIN Player_match pm
ON bb.match_id= pm.match_id
JOIN Player p
ON pm.player_id= p.player_id
GROUP BY pm.Team_Id;


SELECT
  Player_Id,
  COUNT(Match_Id) AS Matches_Played
FROM Player_Match
GROUP BY Player_Id
ORDER BY Matches_Played DESC;


SELECT
  t.Team_Name,
  COUNT(*) AS Matches,
  SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins,
  ROUND(SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END)*100.0 / COUNT(*), 2) AS Win_Rate
From matches m
JOIN Team t1 ON m.Team_1= t1.Team_id
JOIN Team t2 ON m.Team_2= t2.Team_id
JOIN Team t ON m.Match_Winner= t.Team_id
JOIN batting_style
WHERE m.Team_1 = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
   OR m.Team_2 = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
GROUP BY t.Team_Name;


SELECT
    opp.Team_Name AS Opponent,
    COUNT(*) AS Matches,
    SUM(CASE WHEN m.Match_Winner = rcb.Team_Id THEN 1 ELSE 0 END) AS Wins,
    (COUNT(*) - SUM(CASE WHEN m.Match_Winner = rcb.Team_Id THEN 1 ELSE 0 END)) AS Losses,
    ROUND(SUM(CASE WHEN m.Match_Winner = rcb.Team_Id THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS Win_Rate
FROM Matches m
JOIN Team rcb ON rcb.Team_Name = 'Royal Challengers Bangalore'
JOIN Team opp 
     ON ( (m.Team_1 = opp.Team_Id OR m.Team_2 = opp.Team_Id)
          AND opp.Team_Id != rcb.Team_Id )
WHERE m.Team_1 = rcb.Team_Id OR m.Team_2 = rcb.Team_Id
GROUP BY opp.Team_Name
ORDER BY Win_Rate DESC;




SELECT
  p.Player_Name,
  bb.Innings_No,
  ROUND(AVG(bb.Runs_Scored), 2) AS Avg_Runs
FROM Player p
JOIN Player_match pm ON p.Player_Id = pm.Player_Id
JOIN Ball_by_Ball bb ON bb.Match_Id = pm.Match_Id
GROUP BY p.Player_Name, bb.Innings_No
ORDER BY p.Player_Name;



ALTER TABLE Player ADD Gender VARCHAR(10);


SELECT 
b.Bowler,
p.Player_Name,
v.Venue_Name,
bs.Batting_hand AS Gender_Proxy,
COUNT(w.Player_Out)*1.0 /COUNT(DISTINCT m.Match_Id)  as avg_wickets,
RANK()OVER(PARTITION BY bs.batting_hand ORDER BY COUNT(w.Player_Out)*1.0 /COUNT(DISTINCT m.Match_Id)  DESC) AS Gender_Rank
FROM Wicket_Taken w
JOIN Ball_By_Ball b
ON w.Match_Id = b.Match_Id 
AND w.Over_Id = b.Over_Id AND w.Ball_Id= b.Ball_Id AND w.Innings_No = b.Innings_No 
JOIN Matches m ON w.Match_Id = m.Match_Id 
JOIN Venue v
ON m.Venue_Id = v.Venue_Id
JOIN Player p
ON b.Bowler= p.Player_Id
JOIN Batting_Style bs 
ON p.Batting_hand = bs.Batting_Id 
GROUP BY b.Bowler , p.Player_Name, v.Venue_Name, bs.Batting_hand;



SELECT
p.Player_Name,
s.Season_Year,
SUM(b.Runs_Scored) AS total_runs
FROM Ball_by_Ball b
JOIN Matches m On b.Match_Id= m.Match_Id
JOIN Season s ON m.Season_Id= s.Season_Id
Join Player p ON b.Striker= p.Player_Id 
GROUP BY p.Player_Name,
s.Season_Year
ORDER BY p.Player_Name,
s.Season_Year;


SELECT
p.Player_Name,
v.Venue_Name,
SUM(b.Runs_Scored) AS total_runs
FROM Ball_by_Ball b
JOIN Matches m On b.Match_Id= m.Match_Id
JOIN Venue v ON m.Venue_Id = v.Venue_Id
Join Player p ON b.Striker= p.Player_Id 
GROUP BY p.Player_Name,v.Venue_Name
ORDER BY p.Player_Name ,
v.Venue_Name;




objective 

SELECT
td.Toss_Name AS Toss_Decision,
COUNT(*) AS total_Matches,
SUM(CASE WHEN Toss_Winner= Match_Winner THEN 1 ELSE 0 END) AS Toss_winner_won,
ROUND(SUM(CASE WHEN Toss_Winner= Match_Winner THEN 1 ELSE 0 END)* 100/COUNT(*),2) AS Win_percentage
FROM Matches m
JOIN Toss_Decision td
ON m.Toss_Decide= td.Toss_Id
GROUP BY td.Toss_Name;


SELECT
v.Venue_Name,
td.Toss_Name AS Toss_Decision,
COUNT(*) AS total_Matches,
SUM(CASE WHEN Toss_Winner= Match_Winner THEN 1 ELSE 0 END) AS Toss_winner_won,
ROUND(SUM(CASE WHEN Toss_Winner= Match_Winner THEN 1 ELSE 0 END)* 100/COUNT(*),2) AS Win_percentage
FROM Matches m
JOIN Toss_Decision td
ON m.Toss_Decide= td.Toss_Id
JOIN Venue v ON m.Venue_Id= v.Venue_Id
GROUP BY v.Venue_Name,td.Toss_Name
ORDER BY v.Venue_Name, td.Toss_Name;

3
WITH RUNS AS(
SELECT
Striker AS Player_Id, SUM(Runs_scored) AS total_runs
FROM Ball_by_ball
GROUP BY Striker),

Wickets AS (
SELECT bb.Bowler AS Player_id,
COUNT(*) AS Total_Wickets
FROM Wicket_Taken wt
JOIN Ball_by_ball bb
ON wt.Match_Id = bb.Match_Id AND 
 wt.Over_Id = bb.Over_Id 
     AND wt.Ball_Id = bb.Ball_Id 
     AND wt.Innings_No = bb.Innings_No
GROUP BY bb.bowler),
Matches_Played AS( 
SELECT Player_Id,
COUNT(DISTINCT Match_Id) AS Matches
FROM PLayer_match
GROUP BY Player_Id),

Fielding AS (
SELECT fielders AS Player_Id,
COUNT(*) AS Fielding_Dismissals
FROM wicket_taken
WHERE Fielders IS NOT NULL
GROUP BY Fielders),
MOM AS (
SELECT Man_of_the_match AS Player_id,
COUNT(*) AS Mom_Awards
FROM Matches
GROUP BY Man_of_the_match)
SELECT
p.Player_Name,
COALESCE(r.Total_Runs,0) AS Runs,
COALESCE(w.Total_wickets,0) AS wickets,
Coalesce(m.Matches,0) AS Matches_Played,
COALESCE(f.Fielding_Dismissals,0) As Dismissals,
COALESCE(mm.Mom_Awards,0) AS Moms,
ROUND(
    COALESCE(r.Total_Runs, 0) * 0.4 +
    COALESCE(w.Total_Wickets, 0) * 10 * 0.2 +
    COALESCE(m.Matches, 0) * 0.15 +
    COALESCE(f.Fielding_Dismissals, 0) * 2 * 0.1 +
    COALESCE(mm.MOM_Awards, 0) * 5 * 0.15
, 2) AS Composite_Score
FROM Player p
LEFT JOIN Runs r On r.Player_Id= p.Player_Id
LEFT JOIN Wickets w On p.Player_Id= w.Player_Id
LEFT JOIN Matches_Played m ON p.Player_Id= m.Player_Id
LEFT JOIN Fielding f On p.Player_Id= f.Player_Id
LEFT JOIN MOM mm ON p.Player_Id= mm.Player_Id
ORDER BY Composite_Score DESC;

4

WITH PlayerRuns AS (
  SELECT Striker AS Player_Id, SUM(Runs_Scored) AS Total_Runs
  FROM Ball_by_Ball
  GROUP BY Striker
),
PlayerWickets AS (
  SELECT b.Bowler AS Player_Id, COUNT(*) AS Total_Wickets
  FROM Wicket_Taken w
  JOIN Ball_by_Ball b ON w.Match_Id = b.Match_Id
                     AND w.Over_Id = b.Over_Id
                     AND w.Ball_Id = b.Ball_Id
                     AND w.Innings_No = b.Innings_No
  GROUP BY b.Bowler
),
Averages AS (
  SELECT
    (SELECT AVG(Total_Runs) FROM PlayerRuns) AS Avg_Runs,
    (SELECT AVG(Total_Wickets) FROM PlayerWickets) AS Avg_Wickets
),
Combined AS (
  SELECT
    p.Player_Name,
    COALESCE(r.Total_Runs, 0) AS Runs,
    COALESCE(w.Total_Wickets, 0) AS Wickets
  FROM Player p
  LEFT JOIN PlayerRuns r ON p.Player_Id = r.Player_Id
  LEFT JOIN PlayerWickets w ON p.Player_Id = w.Player_Id
)
SELECT *
FROM Combined, Averages
WHERE Runs > Avg_Runs AND Wickets > Avg_Wickets
ORDER BY Runs DESC, Wickets DESC;



select 
m.Season_Id,
p.Player_Name,
SUM(w.Player_out) as total_wickets
FROM  player p
JOIN player_match pm ON pm.player_id = p.player_id
JOIN wicket_taken w ON w.match_id= pm.match_id
JOIN Matches m ON m.match_id = w.match_id
JOIN  Team t ON t.Team_Name = 'Royal Challengers Bangalore'
WHERE t.Team_Id = m.Team_1 OR t.Team_Id = m.Team_2
 group by m.Season_id, p.Player_name
 Order by m.season_ID;

SELECT
  td.toss_name AS Toss_Decision,
  COUNT(*) AS Matches,
  SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Wins,
  ROUND(SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS Win_Pct
FROM  Toss_Decision td
JOIN Matches m
ON td.Toss_Id= m.Toss_Decide
JOIN Team t ON t.Team_Name = 'Royal Challengers Bangalore'
WHERE t.Team_Id = m.Team_1 OR t.Team_Id = m.Team_2
GROUP BY Toss_Decision;





SELECT
CASE WHEN v.Venue_name= 'M.Chinnaswamy Stadium' THEN 'HOME' ELSE 'AWAY'
END AS Match_location,
COUNT(*) AS Matches_Played,
SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS Matches_Won,
ROUND(SUM(CASE  WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END)* 100.0/ COUNT(*) ,2) As Win_Percentage
FROM Matches m
JOIN VENUE v 
ON v.Venue_Id= m.Venue_Id
JOIN Team t ON t.team_Name= 'Royal Challengers Bangalore'
WHERE m.team_1= t.team_id OR m.Team_2 = t.team_id
GROUP BY Match_Location;


  
  
  
-- Team baseline: total matches played by team and wins (one row per team)
CREATE OR REPLACE VIEW team_baseline AS
SELECT
  t.Team_Id,
  t.Team_Name,
  COUNT(DISTINCT m.Match_Id) AS team_total_matches,
  SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) AS team_total_wins,
  ROUND(SUM(CASE WHEN m.Match_Winner = t.Team_Id THEN 1 ELSE 0 END) * 100.0 / NULLIF(COUNT(DISTINCT m.Match_Id),0),2) AS team_win_pct
FROM Team t
LEFT JOIN Matches m
  ON (m.Team_1 = t.Team_Id OR m.Team_2 = t.Team_Id)
GROUP BY t.Team_Id, t.Team_Name;

-- For each player x team: matches played (for that team) and wins when that team won while player was in Player_Match
CREATE OR REPLACE VIEW player_team_performance AS
SELECT
  pm.Player_Id,
  p.Player_Name,
  pm.Team_Id,
  COUNT(DISTINCT pm.Match_Id) AS player_matches_played,
  SUM(CASE WHEN m.Match_Winner = pm.Team_Id THEN 1 ELSE 0 END) AS player_wins_with_team,
  ROUND(SUM(CASE WHEN m.Match_Winner = pm.Team_Id THEN 1 ELSE 0 END) * 100.0 / NULLIF(COUNT(DISTINCT pm.Match_Id),0),2) AS player_win_pct_with_team
FROM Player_Match pm
JOIN Matches m ON pm.Match_Id = m.Match_Id
JOIN Player p ON p.Player_Id = pm.Player_Id
GROUP BY pm.Player_Id, p.Player_Name, pm.Team_Id;

-- Final metric: how much better/worse the team does when this player is present (percentage points)
SELECT
  pt.Player_Id,
  pt.Player_Name,
  tb.Team_Id,
  tb.Team_Name,
  pt.player_matches_played,
  pt.player_wins_with_team,
  pt.player_win_pct_with_team,
  tb.team_total_matches,
  tb.team_total_wins,
  tb.team_win_pct,
  ROUND(pt.player_win_pct_with_team - tb.team_win_pct, 2) AS delta_win_pct
FROM player_team_performance pt
JOIN team_baseline tb ON pt.Team_Id = tb.Team_Id
WHERE pt.player_matches_played >= 10   -- change threshold if you want
ORDER BY delta_win_pct DESC, pt.player_matches_played DESC;


